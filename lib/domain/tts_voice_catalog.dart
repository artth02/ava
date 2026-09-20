import 'entities/tts_voice.dart';

/// Static catalogue of (English) voices A.V.A can speak with.
///
/// Edge voices (online) are Microsoft neural voice ids. Kokoro voices (offline)
/// are voicepack ids from the Kokoro v1.0 model (each needs a speaker id in
/// `core/audio/kokoro_speakers.dart`). Availability is resolved at runtime
/// (network for Edge, weights on disk for Kokoro) — the catalogue only declares
/// what exists. Both English accents are offered wherever English is asked for.
const List<TtsVoice> kTtsVoiceCatalog = <TtsVoice>[
  // ---- English (US) — Edge ----
  TtsVoice(
    id: 'en-US-AvaNeural',
    label: 'Ava · crisp (default)',
    languageTag: 'en-US',
    engine: TtsEngine.edge,
    gender: VoiceGender.female,
    isDefault: true,
  ),
  TtsVoice(
    id: 'en-US-EmmaNeural',
    label: 'Emma · bright',
    languageTag: 'en-US',
    engine: TtsEngine.edge,
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'en-US-JennyNeural',
    label: 'Jenny · steady',
    languageTag: 'en-US',
    engine: TtsEngine.edge,
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'en-US-AndrewNeural',
    label: 'Andrew · calm',
    languageTag: 'en-US',
    engine: TtsEngine.edge,
    gender: VoiceGender.male,
  ),
  TtsVoice(
    id: 'en-US-BrianNeural',
    label: 'Brian · measured',
    languageTag: 'en-US',
    engine: TtsEngine.edge,
    gender: VoiceGender.male,
  ),
  // ---- English (UK) — Edge ----
  TtsVoice(
    id: 'en-GB-SoniaNeural',
    label: 'Sonia · British',
    languageTag: 'en-GB',
    engine: TtsEngine.edge,
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'en-GB-LibbyNeural',
    label: 'Libby · British, light',
    languageTag: 'en-GB',
    engine: TtsEngine.edge,
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'en-GB-RyanNeural',
    label: 'Ryan · British',
    languageTag: 'en-GB',
    engine: TtsEngine.edge,
    gender: VoiceGender.male,
  ),
  TtsVoice(
    id: 'en-GB-ThomasNeural',
    label: 'Thomas · British, calm',
    languageTag: 'en-GB',
    engine: TtsEngine.edge,
    gender: VoiceGender.male,
  ),
  // ---- English (US) — Kokoro (offline) ----
  TtsVoice(
    id: 'af_heart',
    label: 'Heart · warm',
    languageTag: 'en-US',
    engine: TtsEngine.kokoro,
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'af_bella',
    label: 'Bella · warm',
    languageTag: 'en-US',
    engine: TtsEngine.kokoro,
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'af_nicole',
    label: 'Nicole · soft',
    languageTag: 'en-US',
    engine: TtsEngine.kokoro,
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'af_kore',
    label: 'Kore · firm',
    languageTag: 'en-US',
    engine: TtsEngine.kokoro,
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'af_nova',
    label: 'Nova · bright',
    languageTag: 'en-US',
    engine: TtsEngine.kokoro,
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'af_sarah',
    label: 'Sarah · clear',
    languageTag: 'en-US',
    engine: TtsEngine.kokoro,
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'am_michael',
    label: 'Michael · even',
    languageTag: 'en-US',
    engine: TtsEngine.kokoro,
    gender: VoiceGender.male,
  ),
  TtsVoice(
    id: 'am_fenrir',
    label: 'Fenrir · deep',
    languageTag: 'en-US',
    engine: TtsEngine.kokoro,
    gender: VoiceGender.male,
  ),
  // ---- English (UK) — Kokoro (offline) ----
  TtsVoice(
    id: 'bf_emma',
    label: 'Emma · British',
    languageTag: 'en-GB',
    engine: TtsEngine.kokoro,
    gender: VoiceGender.female,
    isDefault: true, // the Kokoro default: the best-rated British voice
  ),
  TtsVoice(
    id: 'bf_isabella',
    label: 'Isabella · British',
    languageTag: 'en-GB',
    engine: TtsEngine.kokoro,
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'bf_alice',
    label: 'Alice · British',
    languageTag: 'en-GB',
    engine: TtsEngine.kokoro,
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'bf_lily',
    label: 'Lily · British',
    languageTag: 'en-GB',
    engine: TtsEngine.kokoro,
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'bm_george',
    label: 'George · British',
    languageTag: 'en-GB',
    engine: TtsEngine.kokoro,
    gender: VoiceGender.male,
  ),
  TtsVoice(
    id: 'bm_fable',
    label: 'Fable · British',
    languageTag: 'en-GB',
    engine: TtsEngine.kokoro,
    gender: VoiceGender.male,
  ),
  TtsVoice(
    id: 'bm_lewis',
    label: 'Lewis · British',
    languageTag: 'en-GB',
    engine: TtsEngine.kokoro,
    gender: VoiceGender.male,
  ),
  TtsVoice(
    id: 'bm_daniel',
    label: 'Daniel · British',
    languageTag: 'en-GB',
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
