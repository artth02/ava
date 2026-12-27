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

  /// A single `.tar.bz2` is extracted into the install dir (a wrapper folder in
  /// the archive is hoisted).
  untarBz2,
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
  /// archive ([InstallKind.unzip] / [InstallKind.untarGz] /
  /// [InstallKind.untarBz2]) this is the temp archive name; its contents are
  /// extracted, not kept.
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

  /// Artifacts to fetch for [os]; empty for an unsupported OS.
  List<RemoteArtifact> artifactsFor(TargetOs os) {
    if (!platforms.contains(os)) return const [];
    return _perOs?[os] ?? _shared ?? const [];
  }
}

// --- pinned versions (RE-VERIFY BEFORE RELEASE) ---------------------------

/// `github.com/ggerganov/whisper.cpp` release tag (weekly `bNNNN`, not semver).
const String kWhisperCppTag = 'b4938'; // TODO(pin): confirm latest with server bin
/// `github.com/ggml-org/llama.cpp` release tag — verified 2026-09-23 against
/// the live releases page (`docs/lore-rag-plan.md`'s model-research notes).
const String kLlamaCppTag = 'b10809';

const _hfWhisper = 'https://huggingface.co/ggerganov/whisper.cpp/resolve/main';
const _hfEmbed = 'https://huggingface.co/$kEmbeddingModelRepo/resolve/main';
const _hfQwen3_0_6b = 'https://huggingface.co/unsloth/Qwen3-0.6B-GGUF/resolve/main';
const _hfQwen3_1_7b = 'https://huggingface.co/unsloth/Qwen3-1.7B-GGUF/resolve/main';
const _hfQwenTts = 'https://huggingface.co/Serveurperso/Qwen3-TTS-GGUF/resolve/main';
const _hfSherpaTransducer =
    'https://huggingface.co/csukuangfj/sherpa-onnx-zipformer-en-2023-04-01/resolve/main';
const _hfSherpaMoonshine =
    'https://huggingface.co/csukuangfj/sherpa-onnx-moonshine-tiny-en-int8/resolve/main';

/// The Qwen voice server: `tts-server.exe` and its DLLs from `qwentts.cpp`
/// (MIT; its notice is in the zip), built for AVX2 CPUs (not for the build
/// machine's own, which would crash older ones) and published as an asset of
/// this project's own release `qwen-engine-1`. **Not published until the
/// asset exists at this URL** (`tool/package_qwen_engine.ps1` makes the zip,
/// prints its size and hash): until then the download fails loud, and the
/// program can be put in `<app-support>/bin/qwen/` by hand.
const String kQwenEngineTag = 'qwen-engine-1';
const String kQwenEngineZip = 'qwen-engine-win-x64.zip';
const String kQwenEngineUrl = 'https://github.com/artth02/ava/releases/download/'
    '$kQwenEngineTag/$kQwenEngineZip';

/// The Kokoro model pack (sherpa-onnx `tts-models` release). If it 404s the asset
/// was renamed: check github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models.
const String kKokoroPackName = 'kokoro-multi-lang-v1_0';
const String kKokoroPackUrl = 'https://github.com/k2-fsa/sherpa-onnx/releases/'
    'download/tts-models/$kKokoroPackName.tar.bz2';

// --- the manifest -------------------------------------------------------

const Map<DependencyId, ManifestEntry> kManifest = {
  DependencyId.embeddingModel: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.embeddingModel,
      title: 'Intent model · MiniLM (384-d)',
      downloadBytes: 24 * 1024 * 1024,
      installBytes: 24 * 1024 * 1024,
    ),
    kind: InstallKind.looseFiles,
    installSubdir: 'embedding',
    shared: [
      RemoteArtifact(
        url: '$_hfEmbed/onnx/model_quantized.onnx',
        // The name OnnxTextEmbedder looks for first (it reads an older
        // install's model.onnx too).
        destName: 'model_quantized.onnx',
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
      title: 'Speech model · tiny.en',
      downloadBytes: 77704715,
      installBytes: 77704715,
    ),
    kind: InstallKind.looseFiles,
    installSubdir: 'models',
    shared: [
      RemoteArtifact(
        url: '$_hfWhisper/ggml-tiny.en.bin',
        destName: 'ggml-tiny.en.bin',
        sizeBytes: 77704715,
      ),
    ],
  ),
  DependencyId.whisperModelStandard: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.whisperModelStandard,
      title: 'Speech model · base.en',
      downloadBytes: 147964211,
      installBytes: 147964211,
    ),
    kind: InstallKind.looseFiles,
    installSubdir: 'models',
    shared: [
      RemoteArtifact(
        url: '$_hfWhisper/ggml-base.en.bin',
        destName: 'ggml-base.en.bin',
        sizeBytes: 147964211,
      ),
    ],
  ),
  DependencyId.whisperModelAccurate: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.whisperModelAccurate,
      title: 'Speech model · small.en',
      downloadBytes: 487614201,
      installBytes: 487614201,
    ),
    kind: InstallKind.looseFiles,
    installSubdir: 'models',
    shared: [
      RemoteArtifact(
        url: '$_hfWhisper/ggml-small.en.bin',
        destName: 'ggml-small.en.bin',
        sizeBytes: 487614201,
      ),
    ],
  ),

  DependencyId.whisperBinary: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.whisperBinary,
      title: 'Speech engine · whisper.cpp',
      downloadBytes: 21147582,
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
          sizeBytes: 21147582,
        ),
      ],
    },
  ),

  DependencyId.sherpaMoonshine: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.sherpaMoonshine,
      title: 'Speech model · Moonshine (sherpa)',
      downloadBytes: 123967539,
      installBytes: 123967539,
    ),
    kind: InstallKind.looseFiles,
    installSubdir: 'sherpa/moonshine',
    // tokens.txt last: the folder only counts as installed once it exists.
    shared: [
      RemoteArtifact(
          url: '$_hfSherpaMoonshine/preprocess.onnx',
          destName: 'preprocess.onnx',
          sizeBytes: 6800738),
      RemoteArtifact(
          url: '$_hfSherpaMoonshine/encode.int8.onnx',
          destName: 'encode.int8.onnx',
          sizeBytes: 18249187),
      RemoteArtifact(
          url: '$_hfSherpaMoonshine/uncached_decode.int8.onnx',
          destName: 'uncached_decode.int8.onnx',
          sizeBytes: 53216096),
      RemoteArtifact(
          url: '$_hfSherpaMoonshine/cached_decode.int8.onnx',
          destName: 'cached_decode.int8.onnx',
          sizeBytes: 45264830),
      RemoteArtifact(
          url: '$_hfSherpaMoonshine/tokens.txt',
          destName: 'tokens.txt',
          sizeBytes: 436688),
    ],
  ),
  DependencyId.sherpaTransducer: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.sherpaTransducer,
      title: 'Speech model · Zipformer (sherpa, biased)',
      downloadBytes: 188837774,
      installBytes: 188837774,
    ),
    kind: InstallKind.looseFiles,
    installSubdir: 'sherpa/transducer',
    shared: [
      RemoteArtifact(
        url: '$_hfSherpaTransducer/encoder-epoch-99-avg-1.int8.onnx',
        destName: 'encoder.int8.onnx',
        sizeBytes: 187789280,
      ),
      RemoteArtifact(
        url: '$_hfSherpaTransducer/decoder-epoch-99-avg-1.int8.onnx',
        destName: 'decoder.int8.onnx',
        sizeBytes: 539246,
      ),
      RemoteArtifact(
        url: '$_hfSherpaTransducer/joiner-epoch-99-avg-1.int8.onnx',
        destName: 'joiner.int8.onnx',
        sizeBytes: 259335,
      ),
      RemoteArtifact(
          url: '$_hfSherpaTransducer/tokens.txt',
          destName: 'tokens.txt',
          sizeBytes: 5048),
      // bpe.vocab is derived from this after the download (bpe_vocab.dart).
      RemoteArtifact(
        url: '$_hfSherpaTransducer/bpe.model',
        destName: 'bpe.model',
        sizeBytes: 244865,
        optional: true,
      ),
    ],
  ),

  DependencyId.kokoroVoices: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.kokoroVoices,
      title: 'Reply voices · Kokoro (offline)',
      downloadBytes: 349906910,
      installBytes: 372 * 1024 * 1024,
    ),
    kind: InstallKind.untarBz2,
    installSubdir: 'kokoro',
    shared: [
      RemoteArtifact(
        url: kKokoroPackUrl,
        destName: '$kKokoroPackName.tar.bz2',
        sizeBytes: 349906910,
      ),
    ],
  ),

  DependencyId.qwenEngine: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.qwenEngine,
      title: 'Voice engine · Qwen3-TTS server',
      downloadBytes: 1419332,
      installBytes: 6 * 1024 * 1024,
    ),
    kind: InstallKind.unzip,
    installSubdir: 'bin/qwen',
    platforms: {TargetOs.windows},
    perOs: {
      TargetOs.windows: [
        RemoteArtifact(
          url: kQwenEngineUrl,
          destName: kQwenEngineZip,
          sizeBytes: 1419332,
          sha256: '3c970ca5457852b36b00377ca659ddd74dfa4da926a4bd1cbd7b58920dfd9516',
        ),
      ],
    },
  ),
  // The two models. The codec goes last: nothing counts as installed until
  // both files are there.
  DependencyId.qwenVoice: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.qwenVoice,
      title: 'Reply voice · Qwen3-TTS (Thursday)',
      downloadBytes: 2079448256 + 291150624,
      installBytes: 2079448256 + 291150624,
    ),
    kind: InstallKind.looseFiles,
    installSubdir: 'qwen',
    platforms: {TargetOs.windows},
    perOs: {
      TargetOs.windows: [
        RemoteArtifact(
          url: '$_hfQwenTts/qwen-talker-1.7b-base-Q8_0.gguf',
          destName: 'qwen-talker-1.7b-base-Q8_0.gguf',
          sizeBytes: 2079448256,
        ),
        RemoteArtifact(
          url: '$_hfQwenTts/qwen-tokenizer-12hz-Q8_0.gguf',
          destName: 'qwen-tokenizer-12hz-Q8_0.gguf',
          sizeBytes: 291150624,
        ),
      ],
    },
  ),

  // Windows-only: llama is CPU-build-first here (no verified macOS asset
  // name), matching how the app actually ships. The CPU zip is the default;
  // vulkan/cuda builds (`llama-$kLlamaCppTag-bin-win-{vulkan,cuda-12.4}-x64.zip`)
  // are manual-placement alternatives, same folder, documented in README.
  DependencyId.llamaBinary: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.llamaBinary,
      title: 'Lore engine · llama.cpp',
      downloadBytes: 20 * 1024 * 1024,
      installBytes: 45 * 1024 * 1024,
    ),
    kind: InstallKind.unzip,
    installSubdir: 'bin/llama',
    platforms: {TargetOs.windows},
    perOs: {
      TargetOs.windows: [
        RemoteArtifact(
          url: 'https://github.com/ggml-org/llama.cpp/releases/download/'
              '$kLlamaCppTag/llama-$kLlamaCppTag-bin-win-cpu-x64.zip',
          destName: 'llama-bin-win-cpu-x64.zip',
        ),
      ],
    },
  ),
  DependencyId.loreModelFast: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.loreModelFast,
      title: 'Lore model · Qwen3-0.6B (fast, default)',
      downloadBytes: 397 * 1024 * 1024,
      installBytes: 397 * 1024 * 1024,
    ),
    kind: InstallKind.looseFiles,
    installSubdir: 'models',
    shared: [
      RemoteArtifact(
        // Kept literal (not LoreModel.fast.fileName) — a const map can't call
        // an instance getter; LoreModel.fast.fileName must match this.
        url: '$_hfQwen3_0_6b/Qwen3-0.6B-Q4_K_M.gguf',
        destName: 'Qwen3-0.6B-Q4_K_M.gguf',
        sizeBytes: 397 * 1024 * 1024,
      ),
    ],
  ),
  DependencyId.loreModelQuality: ManifestEntry(
    spec: DependencySpec(
      id: DependencyId.loreModelQuality,
      title: 'Lore model · Qwen3-1.7B (quality)',
      downloadBytes: 1107409472,
      installBytes: 1107409472,
    ),
    kind: InstallKind.looseFiles,
    installSubdir: 'models',
    shared: [
      RemoteArtifact(
        // Kept literal — see the fast-tier entry's comment above.
        url: '$_hfQwen3_1_7b/Qwen3-1.7B-Q4_K_M.gguf',
        destName: 'Qwen3-1.7B-Q4_K_M.gguf',
        sizeBytes: 1107409472,
        sha256: 'b139949c5bd74937ad8ed8c8cf3d9ffb1e99c866c823204dc42c0d91fa181897',
      ),
    ],
  ),
};
