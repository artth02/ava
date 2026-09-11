/// Pinned download coordinates for every [DependencyId].
///
/// **Checksums / release tags are best-effort and MUST be re-verified before a
/// release** (like `assets/game/defaults/star_citizen_keybinds.json`). `sha256 ==
/// null` means "not pinned yet" — the downloader logs a warning and skips
/// verification rather than blocking. `tool/verify_manifest.dart` HEAD-checks
/// every URL and `tool/refresh_manifest.dart` re-pins sizes + hashes.
library;

import 'dependency.dart';
import '../../domain/intent_engine.dart';

/// Target OS for a platform-specific artifact set.
enum TargetOs { windows, macos, linux }

/// How the downloaded artifact(s) become an install.
enum InstallKind {
  /// Files land directly in the install dir under their [RemoteArtifact.destName].
  looseFiles,

  /// A single `.zip` is extracted into the install dir.
  unzip,

  /// A single `.tar.gz` / `.tgz` is extracted into the install dir.
  untarGz,

  /// No download — `POST /api/pull` against a running Ollama daemon.
  ollamaPull,
}

/// One remote file to fetch.
class RemoteArtifact {
  const RemoteArtifact({
    required this.url,
    required this.destName,
    this.sha256,
    this.sizeBytes = 0,
    this.optional = false,
  });

  /// Absolute https URL.
  final String url;

  /// File name to save as, relative to the dependency's install dir. For an
  /// archive ([InstallKind.unzip] / [InstallKind.untarGz]) this is the temp
  /// archive name; its contents are extracted, not kept.
  final String destName;

  /// Lower-case hex SHA-256, or null when not yet pinned.
  final String? sha256;

  /// Expected size in bytes; `0` when unknown.
  final int sizeBytes;

  /// When true, a 404 is tolerated (e.g. `bpe.model` isn't in every release).
  final bool optional;
}

/// Everything the installer needs for one dependency.
class ManifestEntry {
  const ManifestEntry({
    required this.spec,
    required this.kind,
    required this.installSubdir,
    this.platforms = const {TargetOs.windows, TargetOs.macos, TargetOs.linux},
    Map<TargetOs, List<RemoteArtifact>>? perOs,
    List<RemoteArtifact>? shared,
  })  : _perOs = perOs,
        _shared = shared;

  final DependencySpec spec;
  final InstallKind kind;

  /// Install dir relative to `getApplicationSupportDirectory()`.
  final String installSubdir;

  /// OSes this dependency can be auto-installed on.
  final Set<TargetOs> platforms;

  final Map<TargetOs, List<RemoteArtifact>>? _perOs;
  final List<RemoteArtifact>? _shared;

  /// Artifacts to fetch for [os]; empty for [InstallKind.ollamaPull] or an
  /// unsupported OS.
  List<RemoteArtifact> artifactsFor(TargetOs os) {
    if (!platforms.contains(os)) return const [];
    return _perOs?[os] ?? _shared ?? const [];
  }
}

// --- pinned versions (RE-VERIFY BEFORE RELEASE) ---------------------------

/// `github.com/ggerganov/whisper.cpp` release tag (weekly `bNNNN`, not semver).
const String kWhisperCppTag = 'b4938'; // TODO(pin): confirm latest with server bin
/// `github.com/ggml-org/llama.cpp` release tag.
const String kLlamaCppTag = 'b4938'; // TODO(pin)
/// `github.com/ollama/ollama` release tag.
const String kOllamaTag = 'v0.33.3'; // TODO(pin)

const _hfWhisper = 'https://huggingface.co/ggerganov/whisper.cpp/resolve/main';
const _hfEmbed = 'https://huggingface.co/$kEmbeddingModelRepo/resolve/main';
const _hfLlama =
    'https://huggingface.co/bartowski/Qwen2.5-0.5B-Instruct-GGUF/resolve/main';
const _hfSherpaTransducer =
    'https://huggingface.co/csukuangfj/sherpa-onnx-zipformer-en-2023-04-01/resolve/main';
const _hfSherpaMoonshine =
    'https://huggingface.co/csukuangfj/sherpa-onnx-moonshine-tiny-en-int8/resolve/main';

// --- the manifest -------------------------------------------------------

const Map<DependencyId, ManifestEntry> kManifest = {
  DependencyId.embeddingModel: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.embeddingModel,
      title: 'Intent model — MiniLM (384-d)',
      downloadBytes: 24 * 1024 * 1024,
      installBytes: 24 * 1024 * 1024,
    ),
    kind: InstallKind.looseFiles,
    installSubdir: 'embedding',
    shared: [
      RemoteArtifact(
        url: '$_hfEmbed/onnx/model_quantized.onnx',
        destName: 'model.onnx',
        sizeBytes: 23 * 1024 * 1024,
      ),
      RemoteArtifact(url: '$_hfEmbed/vocab.txt', destName: 'vocab.txt'),
      RemoteArtifact(
        url: '$_hfEmbed/tokenizer_config.json',
        destName: 'tokenizer_config.json',
        optional: true,
      ),
    ],
  ),

  DependencyId.whisperModelFast: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.whisperModelFast,
      title: 'Speech model — tiny.en',
      downloadBytes: 78 * 1024 * 1024,
      installBytes: 78 * 1024 * 1024,
    ),
    kind: InstallKind.looseFiles,
    installSubdir: 'models',
    shared: [
      RemoteArtifact(
        url: '$_hfWhisper/ggml-tiny.en.bin',
        destName: 'ggml-tiny.en.bin',
        sizeBytes: 78 * 1024 * 1024,
      ),
    ],
  ),
  DependencyId.whisperModelStandard: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.whisperModelStandard,
      title: 'Speech model — base.en',
      downloadBytes: 148 * 1024 * 1024,
      installBytes: 148 * 1024 * 1024,
    ),
    kind: InstallKind.looseFiles,
    installSubdir: 'models',
    shared: [
      RemoteArtifact(
        url: '$_hfWhisper/ggml-base.en.bin',
        destName: 'ggml-base.en.bin',
        sizeBytes: 148 * 1024 * 1024,
      ),
    ],
  ),
  DependencyId.whisperModelAccurate: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.whisperModelAccurate,
      title: 'Speech model — small.en',
      downloadBytes: 466 * 1024 * 1024,
      installBytes: 466 * 1024 * 1024,
    ),
    kind: InstallKind.looseFiles,
    installSubdir: 'models',
    shared: [
      RemoteArtifact(
        url: '$_hfWhisper/ggml-small.en.bin',
        destName: 'ggml-small.en.bin',
        sizeBytes: 466 * 1024 * 1024,
      ),
    ],
  ),

  DependencyId.whisperBinary: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.whisperBinary,
      title: 'Speech engine — whisper.cpp',
      downloadBytes: 21 * 1024 * 1024,
      installBytes: 60 * 1024 * 1024,
    ),
    kind: InstallKind.unzip,
    installSubdir: 'bin/whisper',
    platforms: {TargetOs.windows},
    perOs: {
      TargetOs.windows: [
        RemoteArtifact(
          url: 'https://github.com/ggerganov/whisper.cpp/releases/download/'
              '$kWhisperCppTag/whisper-blas-bin-x64.zip',
          destName: 'whisper-blas-bin-x64.zip',
          sizeBytes: 21 * 1024 * 1024,
        ),
      ],
    },
  ),

  DependencyId.sherpaMoonshine: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.sherpaMoonshine,
      title: 'Speech model — Moonshine (sherpa)',
      downloadBytes: 60 * 1024 * 1024,
      installBytes: 60 * 1024 * 1024,
    ),
    kind: InstallKind.looseFiles,
    installSubdir: 'sherpa/moonshine',
    shared: [
      RemoteArtifact(
          url: '$_hfSherpaMoonshine/preprocess.onnx', destName: 'preprocess.onnx'),
      RemoteArtifact(
          url: '$_hfSherpaMoonshine/encode.int8.onnx',
          destName: 'encode.int8.onnx'),
      RemoteArtifact(
          url: '$_hfSherpaMoonshine/uncached_decode.int8.onnx',
          destName: 'uncached_decode.int8.onnx'),
      RemoteArtifact(
          url: '$_hfSherpaMoonshine/cached_decode.int8.onnx',
          destName: 'cached_decode.int8.onnx'),
      RemoteArtifact(
          url: '$_hfSherpaMoonshine/tokens.txt', destName: 'tokens.txt'),
    ],
  ),
  DependencyId.sherpaTransducer: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.sherpaTransducer,
      title: 'Speech model — Zipformer (sherpa, biased)',
      downloadBytes: 100 * 1024 * 1024,
      installBytes: 100 * 1024 * 1024,
    ),
    kind: InstallKind.looseFiles,
    installSubdir: 'sherpa/transducer',
    shared: [
      RemoteArtifact(
        url: '$_hfSherpaTransducer/encoder-epoch-99-avg-1.int8.onnx',
        destName: 'encoder.int8.onnx',
      ),
      RemoteArtifact(
        url: '$_hfSherpaTransducer/decoder-epoch-99-avg-1.int8.onnx',
        destName: 'decoder.int8.onnx',
      ),
      RemoteArtifact(
        url: '$_hfSherpaTransducer/joiner-epoch-99-avg-1.int8.onnx',
        destName: 'joiner.int8.onnx',
      ),
      RemoteArtifact(
          url: '$_hfSherpaTransducer/tokens.txt', destName: 'tokens.txt'),
      // bpe.vocab is derived from this locally (see bpe_vocab.dart).
      RemoteArtifact(
        url: '$_hfSherpaTransducer/bpe.model',
        destName: 'bpe.model',
        optional: true,
      ),
    ],
  ),

  DependencyId.llamaBinary: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.llamaBinary,
      title: 'Intent engine — llama.cpp',
      downloadBytes: 20 * 1024 * 1024,
      installBytes: 45 * 1024 * 1024,
    ),
    kind: InstallKind.unzip,
    installSubdir: 'bin/llama',
    platforms: {TargetOs.windows, TargetOs.macos},
    perOs: {
      TargetOs.windows: [
        RemoteArtifact(
          url: 'https://github.com/ggml-org/llama.cpp/releases/download/'
              '$kLlamaCppTag/llama-$kLlamaCppTag-bin-win-cpu-x64.zip',
          destName: 'llama-bin-win-cpu-x64.zip',
        ),
      ],
      TargetOs.macos: [
        RemoteArtifact(
          url: 'https://github.com/ggml-org/llama.cpp/releases/download/'
              '$kLlamaCppTag/llama-$kLlamaCppTag-bin-macos-arm64.zip',
          destName: 'llama-bin-macos-arm64.zip',
        ),
      ],
    },
  ),
  DependencyId.llamaModel: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.llamaModel,
      title: 'Intent model — Qwen2.5-0.5B (GGUF)',
      downloadBytes: 400 * 1024 * 1024,
      installBytes: 400 * 1024 * 1024,
    ),
    kind: InstallKind.looseFiles,
    installSubdir: 'models',
    shared: [
      RemoteArtifact(
        url: '$_hfLlama/$kLlamaIntentModel',
        destName: kLlamaIntentModel,
        sizeBytes: 400 * 1024 * 1024,
      ),
    ],
  ),

  DependencyId.ollamaRuntime: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.ollamaRuntime,
      title: 'Intent engine — Ollama',
      downloadBytes: 1469175900,
      installBytes: 1600 * 1024 * 1024,
    ),
    kind: InstallKind.unzip,
    installSubdir: 'bin/ollama',
    platforms: {TargetOs.windows, TargetOs.macos},
    perOs: {
      TargetOs.windows: [
        RemoteArtifact(
          url: 'https://github.com/ollama/ollama/releases/download/'
              '$kOllamaTag/ollama-windows-amd64.zip',
          destName: 'ollama-windows-amd64.zip',
          sizeBytes: 1469175900,
        ),
      ],
      TargetOs.macos: [
        RemoteArtifact(
          url: 'https://github.com/ollama/ollama/releases/download/'
              '$kOllamaTag/ollama-darwin.tgz',
          destName: 'ollama-darwin.tgz',
          sizeBytes: 159 * 1024 * 1024,
        ),
      ],
    },
  ),
  DependencyId.ollamaModel: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.ollamaModel,
      title: 'Intent model — $kOllamaIntentModel',
      downloadBytes: 986 * 1024 * 1024,
      installBytes: 986 * 1024 * 1024,
    ),
    kind: InstallKind.ollamaPull,
    installSubdir: '', // managed by the daemon
    shared: [],
  ),
};
