import 'entities/tts_voice.dart';

/// Static catalogue of (English) voices A.V.A can speak with.
///
/// Every voice is a Kokoro voicepack id from the Kokoro v1.0 model (offline;
/// each needs a speaker id in `core/audio/kokoro_speakers.dart`). Whether the
/// model is on disk is resolved at runtime; the catalogue only declares what
/// exists. Both English accents are offered wherever English is asked for.
const List<TtsVoice> kTtsVoiceCatalog = <TtsVoice>[
  // ---- English (US) ----
  TtsVoice(
    id: 'af_heart',
    label: 'Heart · warm',
    languageTag: 'en-US',
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'af_bella',
    label: 'Bella · warm',
    languageTag: 'en-US',
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'af_nicole',
    label: 'Nicole · soft',
    languageTag: 'en-US',
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'af_kore',
    label: 'Kore · firm',
    languageTag: 'en-US',
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'af_nova',
    label: 'Nova · bright',
    languageTag: 'en-US',
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'af_sarah',
    label: 'Sarah · clear',
    languageTag: 'en-US',
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'am_michael',
    label: 'Michael · even',
    languageTag: 'en-US',
    gender: VoiceGender.male,
  ),
  TtsVoice(
    id: 'am_fenrir',
    label: 'Fenrir · deep',
    languageTag: 'en-US',
    gender: VoiceGender.male,
  ),
  // ---- English (UK) ----
  TtsVoice(
    id: 'bf_emma',
    label: 'Emma · British',
    languageTag: 'en-GB',
    gender: VoiceGender.female,
    isDefault: true, // the Kokoro default: the best-rated British voice
  ),
  TtsVoice(
    id: 'bf_isabella',
    label: 'Isabella · British',
    languageTag: 'en-GB',
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'bf_alice',
    label: 'Alice · British',
    languageTag: 'en-GB',
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'bf_lily',
    label: 'Lily · British',
    languageTag: 'en-GB',
    gender: VoiceGender.female,
  ),
  TtsVoice(
    id: 'bm_george',
    label: 'George · British',
    languageTag: 'en-GB',
    gender: VoiceGender.male,
  ),
  TtsVoice(
    id: 'bm_fable',
    label: 'Fable · British',
    languageTag: 'en-GB',
    gender: VoiceGender.male,
  ),
  TtsVoice(
    id: 'bm_lewis',
    label: 'Lewis · British',
    languageTag: 'en-GB',
    gender: VoiceGender.male,
  ),
  TtsVoice(
    id: 'bm_daniel',
    label: 'Daniel · British',
    languageTag: 'en-GB',
    gender: VoiceGender.male,
  ),
  // ---- Qwen3-TTS (a cloned voice; the heavier, more expressive engine) ----
  TtsVoice(
    id: kQwenThursdayVoiceId,
    label: 'Thursday · British, deep',
    languageTag: 'en-GB',
    gender: VoiceGender.female,
    engine: TtsEngine.qwen,
  ),
];

/// The id of the Qwen voice (also the name the server registers it under).
const String kQwenThursdayVoiceId = 'thursday';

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
