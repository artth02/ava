import 'voice_intent.dart';

/// The language A.V.A listens and speaks in. Independent of the UI display
/// language (`localeProvider`) — a player can run the interface in English
/// while giving commands in Portuguese, or vice versa.
enum AssistantLanguage {
  enUS(
    tag: 'en-US',
    englishName: 'English (US)',
    nativeName: 'English (US)',
    intentLanguage: IntentLanguage.en,
  ),
  ptBR(
    tag: 'pt-BR',
    englishName: 'Portuguese (Brazil)',
    nativeName: 'Português (Brasil)',
    intentLanguage: IntentLanguage.pt,
  );

  const AssistantLanguage({
    required this.tag,
    required this.englishName,
    required this.nativeName,
    required this.intentLanguage,
  });

  /// BCP-47 tag used for STT hints and TTS voice matching.
  final String tag;

  /// ISO 639-1 code (`en`, `pt`) for Whisper's `-l` flag.
  String get iso6391 => tag.split('-').first;
  final String englishName;
  final String nativeName;

  /// How this maps onto the intent parser's language hint.
  final IntentLanguage intentLanguage;

  static AssistantLanguage fromTag(String? tag, {AssistantLanguage? fallback}) {
    for (final l in values) {
      if (l.tag == tag) return l;
    }
    return fallback ?? AssistantLanguage.enUS;
  }

  /// Best assistant language for a UI locale code (`en`, `pt`, ...).
  static AssistantLanguage fromLocaleCode(String code) =>
      code.toLowerCase().startsWith('pt')
          ? AssistantLanguage.ptBR
          : AssistantLanguage.enUS;
}
