import 'dart:async' show unawaited;
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../logging/console_log.dart';
import 'pcm_worker.dart';
import 'speech_transcriber.dart';
import 'stt_model.dart';
import 'whisper_model.dart' show filterWhisperText, whisperThreads;

/// [SpeechTranscriber] backed by sherpa-onnx (in-process, FFI). Two model
/// families:
///  * [SttModel.sherpaMoonshine] — fastest raw path, greedy decode.
///  * [SttModel.sherpaTransducer] — offline Zipformer transducer with
///    `modified_beam_search` + a hotwords file so the decoder favours the
///    command vocabulary.
///
/// The recogniser lives on its own isolate ([PcmWorker]): loading a model and
/// every decode are long synchronous FFI calls that would otherwise freeze the
/// UI (and hold up the mic stream) for their whole duration. It is built lazily
/// on the first [transcribe] / [isReady] and reused. A model folder lives at
/// `<app-support>/sherpa/<subdir>/`.
class SherpaTranscriber implements SpeechTranscriber {
  SherpaTranscriber({
    required this.model,
    required this.hotwords,
    this.log,
  });

  final SttModel model;
  final String hotwords;
  final ConsoleLog? log;

  PcmWorker? _worker;
  String? _modelDir;
  Future<void>? _starting;
  bool _failed = false;
  bool _disposed = false;

  @override
  Future<String> describe() async {
    await _ensure();
    final name = _modelDir == null ? 'not installed' : p.basename(_modelDir!);
    return 'sherpa-onnx · ${model.sherpaSubdir} ($name)';
  }

  @override
  Future<bool> isReady() async {
    await _ensure();
    return _worker != null;
  }

  @override
  Future<String> transcribe(Uint8List pcm16) async {
    await _ensure();
    final worker = _worker;
    if (worker == null) return '';
    try {
      return await worker.run(pcm16);
    } catch (e) {
      log?.warning('sherpa transcribe failed: $e');
      return '';
    }
  }

  void dispose() {
    _disposed = true;
    final worker = _worker;
    _worker = null;
    worker?.dispose();
  }

  // --- setup ------------------------------------------------------------

  /// Resolves the model folder and starts the worker, once (concurrent callers
  /// share the same start-up).
  Future<void> _ensure() => _starting ??= _start();

  Future<void> _start() async {
    try {
      _modelDir = await resolveSherpaDir(model);
      if (_modelDir == null) {
        log?.warning('sherpa model "${model.sherpaSubdir}" not found — '
            'drop it in <app-support>/sherpa/${model.sherpaSubdir}/');
        return;
      }
      final worker = await PcmWorker.spawn(
        factory: sherpaJobFactory,
        config: <String, Object?>{
          'model': model.name,
          'dir': _modelDir,
          'hotwords': hotwords,
        },
        onLog: _relay,
      );
      if (_disposed) {
        unawaited(worker.dispose());
        return;
      }
      _worker = worker;
      log?.info('sherpa-onnx ready (${p.basename(_modelDir!)})');
    } catch (e) {
      _failed = true;
      log?.warning('sherpa-onnx unavailable: $e');
    }
  }

  void _relay(String level, String message) {
    if (level == 'warning') {
      log?.warning(message);
    } else {
      log?.info(message);
    }
  }

  bool get failed => _failed;
}

/// Intra-op threads handed to the recogniser. Measured with
/// `tool/bench/pipeline_bench.dart` (24-core CPU, 24 short command clips,
/// transducer): decode p50 was 92 / 82 / 86 / 85 / 88 ms for 1 / 2 / 3 / 4 / 8
/// threads with the identical word error rate — short utterances don't scale
/// with threads, so 2 gives the same latency for half the burst load next to the
/// game. `{model, dir, hotwords, threads?}` in the worker config overrides it.
int sherpaThreads() => whisperThreads().clamp(1, 2);

/// Builds the recogniser inside the worker isolate. Top-level so it can cross
/// the isolate boundary; [config] is `{model, dir, hotwords}`.
PcmJob sherpaJobFactory(
  Object? config,
  void Function(String level, String message) log,
) {
  final c = config! as Map<Object?, Object?>;
  final model = SttModel.values.byName(c['model']! as String);
  sherpa.initBindings(); // per isolate: each loads the native library itself
  return _SherpaJob.build(
    model: model,
    dir: c['dir']! as String,
    hotwords: c['hotwords']! as String,
    threads: (c['threads'] as int?) ?? sherpaThreads(),
    log: log,
  );
}

/// The recogniser and what it needs to live and die: runs only in the worker.
class _SherpaJob implements PcmJob {
  _SherpaJob._(this._recognizer, this._hotwordsFile);

  final sherpa.OfflineRecognizer _recognizer;
  final File? _hotwordsFile;

  @override
  String run(Uint8List pcm16) {
    final stream = _recognizer.createStream();
    try {
      stream.acceptWaveform(samples: _toFloat32(pcm16), sampleRate: 16000);
      _recognizer.decode(stream);
      return filterWhisperText(_recognizer.getResult(stream).text);
    } finally {
      stream.free();
    }
  }

  @override
  void dispose() {
    _recognizer.free();
    try {
      _hotwordsFile?.deleteSync();
    } catch (_) {}
  }

  static _SherpaJob build({
    required SttModel model,
    required String dir,
    required String hotwords,
    required int threads,
    required void Function(String level, String message) log,
  }) {
    final tokens = p.join(dir, 'tokens.txt');

    // Hotword biasing needs a real `bpe.vocab` (the sentencepiece `bpe.model`
    // is not accepted here — feeding it aborts recogniser init). Without it the
    // transducer still runs, just unbiased.
    final bpeVocab = firstExisting(dir, const ['bpe.vocab']);
    final canBias = model.supportsHotwords && bpeVocab.isNotEmpty;

    final sherpa.OfflineModelConfig modelConfig;
    final String decoding;

    if (model == SttModel.sherpaMoonshine) {
      decoding = 'greedy_search';
      modelConfig = sherpa.OfflineModelConfig(
        moonshine: sherpa.OfflineMoonshineModelConfig(
          preprocessor: firstExisting(dir, const [
            'preprocess.onnx', 'preprocessor.onnx', 'preprocess.int8.onnx',
          ]),
          encoder: firstExisting(dir, const [
            'encode.int8.onnx', 'encode.onnx', 'encoder.int8.onnx',
            'encoder.onnx',
          ]),
          uncachedDecoder: firstExisting(dir, const [
            'uncached_decode.int8.onnx', 'uncached_decode.onnx',
          ]),
          cachedDecoder: firstExisting(dir, const [
            'cached_decode.int8.onnx', 'cached_decode.onnx',
          ]),
        ),
        tokens: tokens,
        numThreads: threads,
        debug: false,
        modelType: 'moonshine',
      );
    } else {
      decoding = canBias ? 'modified_beam_search' : 'greedy_search';
      modelConfig = sherpa.OfflineModelConfig(
        transducer: sherpa.OfflineTransducerModelConfig(
          encoder: firstExisting(dir, const [
            'encoder.int8.onnx', 'encoder.onnx',
          ]),
          decoder: firstExisting(dir, const [
            'decoder.int8.onnx', 'decoder.onnx',
          ]),
          joiner: firstExisting(dir, const [
            'joiner.int8.onnx', 'joiner.onnx',
          ]),
        ),
        tokens: tokens,
        numThreads: threads,
        debug: false,
        modelType: 'transducer',
        modelingUnit: canBias ? 'bpe' : '',
        bpeVocab: canBias ? bpeVocab : '',
      );
      if (model.supportsHotwords && !canBias) {
        log('warning',
            'sherpa transducer: no bpe.vocab in $dir — hotword biasing '
            'off (run tool/fetch_sherpa.dart to generate it)');
      }
    }

    File? hotwordsFile;
    var hotwordsPath = '';
    if (canBias && hotwords.trim().isNotEmpty) {
      hotwordsFile = File(p.join(
        Directory.systemTemp.path,
        // One file per load: the word list changes while the app runs (a
        // persona's call word), and the old recogniser's dispose deletes its
        // file after the new one has written the same name.
        'ava-hotwords-${model.name}-${DateTime.now().microsecondsSinceEpoch}.txt',
      ))
        ..writeAsStringSync(hotwords);
      hotwordsPath = hotwordsFile.path;
    }

    final recognizer = sherpa.OfflineRecognizer(
      sherpa.OfflineRecognizerConfig(
        model: modelConfig,
        decodingMethod: decoding,
        hotwordsFile: hotwordsPath,
        hotwordsScore: 2.0,
      ),
    );
    return _SherpaJob._(recognizer, hotwordsFile);
  }

  static Float32List _toFloat32(Uint8List pcm16) {
    final view = ByteData.sublistView(pcm16);
    final n = pcm16.lengthInBytes ~/ 2;
    final out = Float32List(n);
    for (var i = 0; i < n; i++) {
      out[i] = view.getInt16(i * 2, Endian.little) / 32768.0;
    }
    return out;
  }
}
