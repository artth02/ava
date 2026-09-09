import 'entities/tts_voice.dart';

/// Static catalogue of (English) voices A.V.A can speak with.
///
/// Edge voices (online) are Microsoft neural voice ids. Kokoro voices (offline)
/// are voicepack ids from the Kokoro v1.0 ONNX model. Availability is resolved
/// at runtime (network for Edge, weights on disk for Kokoro) — the catalogue
/// only declares what exists.
const List<TtsVoice> kTtsVoiceCatalog = <TtsVoice>[
  // ---- English (US) — Edge ----
  TtsVoice(
    id: 'en-US-AvaNeural',
    label: 'Ava — crisp (default)',
    languageTag: 'en-US',
    engine: TtsEngine.edge,
    gender: VoiceGender.female,
    isDefault: true,
  ),
  TtsVoice(
    id: 'en-US-EmmaNeural',
    label: 'Emma — bright',
    languageTag: 'en-US',
    engine: TtsEngine.edge,
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'en-US-JennyNeural',
    label: 'Jenny — steady',
    languageTag: 'en-US',
    engine: TtsEngine.edge,
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'en-US-AndrewNeural',
    label: 'Andrew — calm',
    languageTag: 'en-US',
    engine: TtsEngine.edge,
    gender: VoiceGender.male,
  ),
  TtsVoice(
    id: 'en-US-BrianNeural',
    label: 'Brian — measured',
    languageTag: 'en-US',
    engine: TtsEngine.edge,
    gender: VoiceGender.male,
  ),
  // ---- English (US) — Kokoro (offline) ----
  TtsVoice(
    id: 'af_bella',
    label: 'Bella — warm',
    languageTag: 'en-US',
    engine: TtsEngine.kokoro,
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'af_nicole',
    label: 'Nicole — soft',
    languageTag: 'en-US',
    engine: TtsEngine.kokoro,
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'am_michael',
    label: 'Michael — even',
    languageTag: 'en-US',
    engine: TtsEngine.kokoro,
    gender: VoiceGender.male,
  ),
];

/// Catalogue voices limited to a single engine, in catalogue order (default
/// first).
List<TtsVoice> catalogueVoicesFor(TtsEngine engine) => [
      for (final v in kTtsVoiceCatalog)
        if (v.engine == engine) v,
    ]..sort((a, b) {
        if (a.isDefault != b.isDefault) return a.isDefault ? -1 : 1;
        return a.label.compareTo(b.label);
      });

TtsVoice defaultVoice() => kTtsVoiceCatalog.firstWhere(
      (v) => v.isDefault,
      orElse: () => kTtsVoiceCatalog.first,
    );

TtsVoice? voiceById(String? id) {
  if (id == null) return null;
  for (final v in kTtsVoiceCatalog) {
    if (v.id == id) return v;
  }
  return null;
}
