// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppL10nEn extends AppL10n {
  AppL10nEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'A.V.A';

  @override
  String get sidebarProfiles => 'Profiles';

  @override
  String get statusDiscovered => 'Auto-discovered';

  @override
  String get statusMissing => 'Not found';

  @override
  String get statusUnknown => 'Not scanned';

  @override
  String get tacticalConsole => 'Console';

  @override
  String get tacticalKeybinds => 'Bindings';

  @override
  String get tacticalSettings => 'Voice & Language';

  @override
  String get micIdle => 'Mic idle';

  @override
  String get micListening => 'Listening';

  @override
  String get searchBindingsHint => 'Filter bindings…';

  @override
  String get devQueryHint => 'Type a command (dev)…';

  @override
  String get devQuerySend => 'Send';

  @override
  String get bindingsInjectable => 'injectable';

  @override
  String get bindingsUnbound => 'unbound';

  @override
  String get ollamaReady => 'Ollama ready';

  @override
  String get ollamaExternal => 'Ollama (external)';

  @override
  String get ollamaOffline => 'Ollama offline — keyword mode';

  @override
  String get languageEnglish => 'English';

  @override
  String get languagePortuguese => 'Português';
}
