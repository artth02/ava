/// Kokoro voice name → speaker id inside the sherpa-onnx `kokoro-multi-lang-v1_0`
/// pack (`voices.bin` stores the voices sorted by name, so the id is the voice's
/// position in that order).
///
/// Built from that naming scheme, then **checked against the real pack**: it holds
/// [kKokoroSpeakerCount] voices, and the pitch of each rendered voice
/// (`tool/kokoro_probe.dart`) flips between female and male exactly at the block
/// boundaries this table implies (af 0-10, am 11-19, bf 20-23, bm 24-27). Nothing
/// can check the order *inside* a block except listening. [kKokoroSpeakerCount] is
/// verified against the loaded model at start-up, so a pack with a different
/// voice count fails loudly rather than speaking with the wrong voice.
const Map<String, int> kKokoroSpeakerIds = {
  // American English, female
  'af_alloy': 0,
  'af_aoede': 1,
  'af_bella': 2,
  'af_heart': 3,
  'af_jessica': 4,
  'af_kore': 5,
  'af_nicole': 6,
  'af_nova': 7,
  'af_river': 8,
  'af_sarah': 9,
  'af_sky': 10,
  // American English, male
  'am_adam': 11,
  'am_echo': 12,
  'am_eric': 13,
  'am_fenrir': 14,
  'am_liam': 15,
  'am_michael': 16,
  'am_onyx': 17,
  'am_puck': 18,
  'am_santa': 19,
  // British English, female
  'bf_alice': 20,
  'bf_emma': 21,
  'bf_isabella': 22,
  'bf_lily': 23,
  // British English, male
  'bm_daniel': 24,
  'bm_fable': 25,
  'bm_george': 26,
  'bm_lewis': 27,
};

/// Voices the `kokoro-multi-lang-v1_0` pack holds: the 28 English ones above
/// plus Spanish, French, Hindi, Italian, Japanese, Portuguese and Chinese (the
/// sherpa docs say 53; the pack A.V.A downloads reports 54).
const int kKokoroSpeakerCount = 54;

/// Which pronunciation dictionary a voice needs: `a*` voices are American
/// English, `b*` British. Kokoro reads the same words differently in each, and
/// the lexicon is chosen when the model loads.
enum KokoroAccent {
  us('lexicon-us-en.txt'),
  gb('lexicon-gb-en.txt');

  const KokoroAccent(this.lexiconFile);
  final String lexiconFile;
}

KokoroAccent kokoroAccentOf(String voiceId) =>
    voiceId.startsWith('b') ? KokoroAccent.gb : KokoroAccent.us;
