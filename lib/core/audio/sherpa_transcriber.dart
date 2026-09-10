import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../logging/console_log.dart';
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
/// The recogniser is built lazily on the first [transcribe] / [isReady] and
/// reused. A model folder lives at `<app-support>/sherpa/<subdir>/`.
class SherpaTranscriber implements SpeechTranscriber {
  SherpaTranscriber({
    required this.model,
    required this.hotwords,
    this.log,
  });

  final SttModel model;
  final String hotwords;
  final ConsoleLog? log;

  static bool _bindingsReady = false;

  sherpa.OfflineRecognizer? _recognizer;
  String? _modelDir;
  File? _hotwordsFile;
  bool _resolved = false;
  bool _failed = false;

  @override
  Future<String> describe() async {
    await _ensure();
    final name = _modelDir == null ? 'not installed' : p.basename(_modelDir!);
    return 'sherpa-onnx · ${model.sherpaSubdir} ($name)';
  }

  @override
  Future<bool> isReady() async {
    await _ensure();
    return _recognizer != null;
  }

  @override
  Future<String> transcribe(Uint8List pcm16) async {
    await _ensure();
    final rec = _recognizer;
    if (rec == null) return '';

    sherpa.OfflineStream? stream;
    try {
      stream = rec.createStream();
      stream.acceptWaveform(
        samples: _toFloat32(pcm16),
        sampleRate: 16000,
      );
      rec.decode(stream);
      return filterWhisperText(rec.getResult(stream).text);
    } catch (e) {
      log?.warning('sherpa transcribe failed: $e');
      return '';
    } finally {
      stream?.free();
    }
  }

  void dispose() {
    _recognizer?.free();
    _recognizer = null;
    try {
      _hotwordsFile?.deleteSync();
    } catch (_) {}
  }

  // --- setup ------------------------------------------------------------

  Future<void> _ensure() async {
    if (_resolved) return;
    _resolved = true;
    try {
      if (!_bindingsReady) {
        sherpa.initBindings();
        _bindingsReady = true;
      }
      _modelDir = await resolveSherpaDir(model);
      if (_modelDir == null) {
        log?.warning('sherpa model "${model.sherpaSubdir}" not found — '
            'drop it in <app-support>/sherpa/${model.sherpaSubdir}/');
        return;
      }
      _recognizer = _build(_modelDir!);
      log?.info('sherpa-onnx ready (${p.basename(_modelDir!)})');
    } catch (e) {
      _failed = true;
      log?.warning('sherpa-onnx unavailable: $e');
    }
  }

  sherpa.OfflineRecognizer _build(String dir) {
    final tokens = p.join(dir, 'tokens.txt');
    final threads = whisperThreads().clamp(1, 4);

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
        log?.warning('sherpa transducer: no bpe.vocab in $dir — hotword biasing '
            'off (run tool/fetch_sherpa.dart to generate it)');
      }
    }

    var hotwordsPath = '';
    if (canBias && hotwords.trim().isNotEmpty) {
      _hotwordsFile = File(p.join(
        Directory.systemTemp.path,
        'ava-hotwords-${model.name}.txt',
      ))
        ..writeAsStringSync(hotwords);
      hotwordsPath = _hotwordsFile!.path;
    }

    return sherpa.OfflineRecognizer(
      sherpa.OfflineRecognizerConfig(
        model: modelConfig,
        decodingMethod: decoding,
        hotwordsFile: hotwordsPath,
        hotwordsScore: 2.0,
      ),
    );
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

  bool get failed => _failed;
}
