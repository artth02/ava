import 'entities/tts_voice.dart';

/// Static catalogue of voices A.V.A can speak with, per supported language.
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

  // ---- Português (Brasil) — Edge ----
  TtsVoice(
    id: 'pt-BR-FranciscaNeural',
    label: 'Francisca — quente (padrão)',
    languageTag: 'pt-BR',
    engine: TtsEngine.edge,
    gender: VoiceGender.female,
    isDefault: true,
  ),
  TtsVoice(
    id: 'pt-BR-ThalitaNeural',
    label: 'Thalita — clara',
    languageTag: 'pt-BR',
    engine: TtsEngine.edge,
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'pt-BR-BrendaNeural',
    label: 'Brenda — jovem',
    languageTag: 'pt-BR',
    engine: TtsEngine.edge,
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'pt-BR-AntonioNeural',
    label: 'Antônio — firme',
    languageTag: 'pt-BR',
    engine: TtsEngine.edge,
    gender: VoiceGender.male,
  ),
  // ---- Português (Brasil) — Kokoro (offline) ----
  TtsVoice(
    id: 'pf_dora',
    label: 'Dora — natural',
    languageTag: 'pt-BR',
    engine: TtsEngine.kokoro,
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'pm_alex',
    label: 'Alex — neutro',
    languageTag: 'pt-BR',
    engine: TtsEngine.kokoro,
    gender: VoiceGender.male,
  ),
];

Iterable<TtsVoice> voicesFor(String languageTag) =>
    kTtsVoiceCatalog.where((v) => v.languageTag == languageTag);

/// Catalogue voices for one language limited to a single engine, in catalogue
/// order (default first).
List<TtsVoice> catalogueVoicesFor(String languageTag, TtsEngine engine) => [
      for (final v in kTtsVoiceCatalog)
        if (v.languageTag == languageTag && v.engine == engine) v,
    ]..sort((a, b) {
        if (a.isDefault != b.isDefault) return a.isDefault ? -1 : 1;
        return a.label.compareTo(b.label);
      });

TtsVoice defaultVoiceFor(String languageTag) => voicesFor(languageTag).firstWhere(
      (v) => v.isDefault,
      orElse: () => voicesFor(languageTag).first,
    );

TtsVoice? voiceById(String? id) {
  if (id == null) return null;
  for (final v in kTtsVoiceCatalog) {
    if (v.id == id) return v;
  }
  return null;
}
