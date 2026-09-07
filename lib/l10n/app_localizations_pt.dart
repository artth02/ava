// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppL10nPt extends AppL10n {
  AppL10nPt([String locale = 'pt']) : super(locale);

  @override
  String get appTitle => 'A.V.A';

  @override
  String get sidebarProfiles => 'Perfis';

  @override
  String get statusDiscovered => 'Descoberto';

  @override
  String get statusMissing => 'Não encontrado';

  @override
  String get statusUnknown => 'Não verificado';

  @override
  String get tacticalConsole => 'Console';

  @override
  String get tacticalKeybinds => 'Comandos';

  @override
  String get tacticalSettings => 'Voz & Idioma';

  @override
  String get micIdle => 'Microfone inativo';

  @override
  String get micListening => 'Ouvindo';

  @override
  String get searchBindingsHint => 'Filtrar comandos…';

  @override
  String get devQueryHint => 'Digite um comando (dev)…';

  @override
  String get devQuerySend => 'Enviar';

  @override
  String get bindingsInjectable => 'injetável';

  @override
  String get bindingsUnbound => 'sem tecla';

  @override
  String get ollamaReady => 'Ollama pronto';

  @override
  String get ollamaExternal => 'Ollama (externo)';

  @override
  String get ollamaOffline => 'Ollama offline — modo palavra-chave';

  @override
  String get languageEnglish => 'English';

  @override
  String get languagePortuguese => 'Português';

  @override
  String get settingsLanguage => 'Idioma';

  @override
  String get settingsTtsEngine => 'Motor de voz (TTS)';

  @override
  String get settingsTtsStub =>
      'edge-tts / Kokoro-TTS — configurável numa versão futura';

  @override
  String get settingsMicrophone => 'Microfone';

  @override
  String get settingsMicRefresh => 'Atualizar lista de dispositivos';

  @override
  String get settingsMicNone => 'Nenhum dispositivo de entrada encontrado';

  @override
  String get settingsMicSystemDefault => 'Padrão do sistema';

  @override
  String get settingsMicDefaultTag => 'padrão';

  @override
  String get settingsMicPermissionNeeded => 'Acesso ao microfone não concedido';

  @override
  String get settingsMicGrant => 'Conceder acesso';
}
