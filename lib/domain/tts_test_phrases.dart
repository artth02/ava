/// Sample lines for the "test voice" button. Up to five per language, each a
/// real, meaningful sentence chosen to exercise a wide spread of phonemes,
/// digits and stress patterns so the user can judge a voice quickly.
const Map<String, List<String>> kTtsTestPhrases = <String, List<String>>{
  'en': <String>[
    'Landing gear retracted, quantum drive spooling to eighty-seven percent.',
    'Six enemy fighters just jumped in — angle the shields forward and divert power to weapons.',
    'The quick brown fox jumps over the lazy dog while the hangar doors close.',
    'Confirm your heading: are we burning for Yela or holding position near the station?',
    'Whisper-quiet thrusters, a bright flare on the horizon, and thirty klicks to the wreck.',
  ],
  'pt': <String>[
    'Trem de pouso recolhido, motor quântico carregando a oitenta e sete por cento.',
    'Seis caças inimigos acabaram de saltar — reforce os escudos à frente e mande energia para as armas.',
    'Um pequeno jabuti xereta viu dez cegonhas felizes voando sobre o hangar.',
    'Confirme o rumo: vamos acelerar até Yela ou manter posição perto da estação?',
    'Propulsores silenciosos, um clarão no horizonte e trinta quilômetros até os destroços.',
  ],
};

/// The phrase list for [iso6391] (`en`, `pt`), falling back to English.
List<String> testPhrasesFor(String iso6391) =>
    kTtsTestPhrases[iso6391] ?? kTtsTestPhrases['en']!;
