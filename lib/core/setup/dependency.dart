/// Value types for the runtime-dependency auto-installer.
///
/// Pure Dart. The pinned URLs / sizes / checksums live in
/// `artifact_manifest.dart`; the on-disk probes in `dependency_probe.dart`.
library;

/// One provisionable piece A.V.A can download and place itself.
enum DependencyId {
  /// 384-dim ONNX sentence-embedding model — `IntentEngine.embedding` and
  /// (later) the lore-RAG store. Loose files.
  embeddingModel,

  /// `llama-server` executable (`llama.cpp` release zip).
  llamaBinary,

  /// GGUF weights for `llama-server` (`IntentEngine.llama`).
  llamaModel,

  /// Ollama daemon binary (`IntentEngine.ollama`, when no external instance).
  ollamaRuntime,

  /// `qwen2.5:1.5b` pulled into a running Ollama daemon.
  ollamaModel,

  /// `whisper-server` + `whisper-cli` (`whisper.cpp` release zip, Windows).
  whisperBinary,

  /// `ggml-tiny.en.bin` — `SttModel.whisperFast`.
  whisperModelFast,

  /// `ggml-base.en.bin` — `SttModel.whisperStandard`.
  whisperModelStandard,

  /// `ggml-small.en.bin` — `SttModel.whisperAccurate`.
  whisperModelAccurate,

  /// sherpa-onnx Moonshine model folder — `SttModel.sherpaMoonshine`.
  sherpaMoonshine,

  /// sherpa-onnx Zipformer transducer folder (+ derived `bpe.vocab`) —
  /// `SttModel.sherpaTransducer`.
  sherpaTransducer;

  /// Whether this id is a model pulled through the Ollama daemon API rather
  /// than a file A.V.A downloads directly.
  bool get isOllamaPull => this == DependencyId.ollamaModel;
}

/// Result of probing one [DependencyId] on disk.
enum DependencyStatus {
  /// Resolvers find it; ready to use.
  satisfied,

  /// A partial download (`<dest>.part`) exists, or the piece is usable but
  /// degraded (a sherpa transducer without `bpe.vocab` — runs unbiased).
  partial,

  /// Not present.
  missing,

  /// Cannot be auto-installed on this OS (e.g. `whisperBinary` on macOS).
  unsupportedPlatform,
}

/// Coarse stage of an in-flight install, for the progress UI.
enum DownloadPhase { connecting, downloading, verifying, extracting, placing, done }

/// A single progress tick emitted while installing a dependency.
class DownloadProgress {
  const DownloadProgress({
    required this.phase,
    this.received = 0,
    this.total,
  });

  final DownloadPhase phase;

  /// Bytes fetched so far (download phase) — cumulative.
  final int received;

  /// Total bytes when the server reports a length, else null.
  final int? total;

  /// `0.0..1.0`, or null when the total is unknown.
  double? get fraction =>
      (total != null && total! > 0) ? (received / total!).clamp(0.0, 1.0) : null;

  @override
  String toString() =>
      'DownloadProgress(${phase.name}, $received/${total ?? '?'})';
}

/// Static description of a dependency — what to show and how big it is.
/// The transport details (URLs, checksums) are in `artifact_manifest.dart`.
class DependencySpec {
  const DependencySpec({
    required this.id,
    required this.title,
    required this.downloadBytes,
    required this.installBytes,
  });

  final DependencyId id;

  /// Human label for the wizard / settings row, e.g. `Speech model — base.en`.
  final String title;

  /// Sum of the artifact download sizes, bytes. `0` when not yet pinned.
  final int downloadBytes;

  /// Approximate on-disk footprint after extraction, bytes.
  final int installBytes;
}
