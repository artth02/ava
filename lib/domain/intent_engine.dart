/// Which Layer-2 strategy turns a transcript into a [VoiceIntent].
///
/// Mirrors `SttModel`: a persisted user choice (`SettingsStore.intentEngine`),
/// each value naming the runtime dependency it needs. The keyword fast path
/// (`FakeIntentParser`) runs ahead of every non-[keyword] engine regardless —
/// these values only pick what handles a keyword miss.
library;

enum IntentEngine {
  /// Offline keyword + edit-distance + phonetic matching only. No dependency.
  keyword,

  /// 384-dim ONNX sentence-embedding + cosine match over `kIntentCatalog`.
  /// The default: small model, in-process (FFI), deterministic, no subprocess.
  embedding;

  /// Used for an unknown / unset persisted value.
  static const fallback = IntentEngine.embedding;

  String get id => name;

  static IntentEngine fromId(String? id) => switch (id) {
        'keyword' => IntentEngine.keyword,
        // 'embedding' / null / unknown / the removed legacy 'llama' value /
        // any other persisted value
        _ => IntentEngine.embedding,
      };

  /// True when the engine can run with nothing downloaded.
  bool get isSelfContained => this == IntentEngine.keyword;
}

/// HuggingFace repo id for the 384-dim sentence-embedding model shared by
/// [IntentEngine.embedding] and (later) the lore-RAG store. 384 dims is locked
/// by `LoreChunk`'s `@HnswIndex(dimensions: 384)`.
const String kEmbeddingModelRepo = 'Xenova/all-MiniLM-L6-v2';
