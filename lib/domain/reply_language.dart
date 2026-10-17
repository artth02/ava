/// Reply languages the lore LLM (Qwen3, a 119-language training mix) can be
/// asked to answer in — curated, not the model's full range. Retrieval and
/// STT stay English-only regardless (`docs/lore-rag-plan.md` §7): only the
/// LLM's *output* language changes. Command confirmations always stay
/// English too — this is the lore-answer language seam only.
library;

class ReplyLanguage {
  const ReplyLanguage(this.tag, this.name);

  /// BCP-47 tag, e.g. `en-US`.
  final String tag;

  /// English display name (the dropdown is itself English-only).
  final String name;
}

const List<ReplyLanguage> kReplyLanguages = [
  ReplyLanguage('en-US', 'English'),
  ReplyLanguage('pt-BR', 'Portuguese'),
  ReplyLanguage('es-ES', 'Spanish'),
  ReplyLanguage('de-DE', 'German'),
  ReplyLanguage('fr-FR', 'French'),
  ReplyLanguage('it-IT', 'Italian'),
  ReplyLanguage('pl-PL', 'Polish'),
  ReplyLanguage('ru-RU', 'Russian'),
  ReplyLanguage('zh-CN', 'Chinese'),
  ReplyLanguage('ja-JP', 'Japanese'),
  ReplyLanguage('ko-KR', 'Korean'),
];

const String kDefaultReplyLanguageTag = 'en-US';

/// True for any English tag (`en`, `en-US`, `en-GB`): the language the
/// response builder already writes in, so no LLM is needed to reply.
bool isEnglishReply(String tag) => tag.split('-').first.toLowerCase() == 'en';

/// Display name for [tag], or English when [tag] isn't in [kReplyLanguages].
String replyLanguageName(String tag) => kReplyLanguages
    .firstWhere((l) => l.tag == tag, orElse: () => kReplyLanguages.first)
    .name;
