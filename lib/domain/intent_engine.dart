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
  embedding,

  /// Grammar-constrained JSON extraction from a local `llama-server`
  /// (`llama.cpp`). Needs the binary + a small GGUF.
  llama;

  /// Used for an unknown / unset persisted value.
  static const fallback = IntentEngine.embedding;

  String get id => name;

  static IntentEngine fromId(String? id) => switch (id) {
        'keyword' => IntentEngine.keyword,
        'llama' => IntentEngine.llama,
        // 'embedding' / null / unknown / any legacy value (incl. old 'ollama')
        _ => IntentEngine.embedding,
      };

  /// True when the engine can run with nothing downloaded.
  bool get isSelfContained => this == IntentEngine.keyword;
}

/// llama.cpp GGUF file name the [IntentEngine.llama] path loads.
const String kLlamaIntentModel = 'Qwen2.5-0.5B-Instruct-Q4_K_M.gguf';

/// HuggingFace repo id for the 384-dim sentence-embedding model shared by
/// [IntentEngine.embedding] and (later) the lore-RAG store. 384 dims is locked
/// by `LoreChunk`'s `@HnswIndex(dimensions: 384)`.
const String kEmbeddingModelRepo = 'Xenova/all-MiniLM-L6-v2';
