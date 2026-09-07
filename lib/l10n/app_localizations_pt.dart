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
  String get tacticalCommands => 'Comandos';

  @override
  String cmdEnabledCount(int enabled, int total) {
    return '$enabled de $total ativados';
  }

  @override
  String get cmdEnableAll => 'Ativar todos';

  @override
  String get cmdDisableAll => 'Desativar todos';

  @override
  String get cmdCatFlight => 'Voo';

  @override
  String get cmdCatPower => 'Energia';

  @override
  String get cmdCatQuantum => 'Quantum';

  @override
  String get cmdCatCombat => 'Combate';

  @override
  String get cmdCatScanning => 'Escaneamento & indústria';

  @override
  String get cmdCatShip => 'Sistemas da nave';

  @override
  String get cmdCatHud => 'HUD & apps';

  @override
  String get cmdCatSeat => 'Assento & ejeção';

  @override
  String get cmdCatOnFoot => 'A pé';

  @override
  String get consoleVerbose => 'Detalhado';

  @override
  String get consoleAwaiting => 'AGUARDANDO COMANDO';

  @override
  String get consoleQuietHint =>
      'NENHUMA ATIVIDADE DO PIPELINE AINDA\native o modo Detalhado para ver todos os logs';

  @override
  String consoleHiddenCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'linhas detalhadas ocultas',
      one: 'linha detalhada oculta',
    );
    return '$count $_temp0';
  }

  @override
  String get tacticalKeybinds => 'Teclas';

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
  String get bindingsUsingDefaults => 'Usando padrões internos';

  @override
  String get bindingsManual => 'manual';

  @override
  String get bindingsBrowse => 'Procurar';

  @override
  String get bindingsClear => 'Limpar';

  @override
  String get bindingsRescan => 'Re-escanear a instalação';

  @override
  String get bindingsAutoDetect => 'Detecção automática';

  @override
  String bindingsFoundCount(int count) {
    return '$count encontrado(s)';
  }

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

  @override
  String get settingsUiLanguage => 'Idioma da interface';

  @override
  String get settingsUiLanguageHint => 'Idioma dos menus e rótulos';

  @override
  String get settingsAssistantLanguage => 'Idioma do assistente';

  @override
  String get settingsAssistantLanguageHint =>
      'Idioma em que você fala os comandos e a A.V.A responde';

  @override
  String get settingsVoice => 'Voz';

  @override
  String get settingsVoiceHint =>
      'Voz de resposta para o idioma do assistente selecionado';

  @override
  String get settingsSpokenReplies => 'Respostas faladas';

  @override
  String get settingsSpokenRepliesHint =>
      'A A.V.A fala uma confirmação curta após cada comando';

  @override
  String get settingsSpokenRepliesOff =>
      'Comandos executam em silêncio — sem voz.';

  @override
  String get settingsVoiceSource => 'Fonte de voz';

  @override
  String get voiceSourceEdge => 'Edge · neural online';

  @override
  String get voiceSourceKokoro => 'Kokoro · neural offline';

  @override
  String get voiceSourceSystem => 'Sistema · nativo do SO';

  @override
  String get settingsVoiceVolume => 'Volume';

  @override
  String get voiceTest => 'Testar';

  @override
  String get voiceUnsupported => 'fora desta versão';

  @override
  String get settingsVoiceRefresh => 'Reverificar disponibilidade das vozes';

  @override
  String get voiceReady => 'pronta';

  @override
  String get voiceNeedsNetwork => 'precisa de internet';

  @override
  String get voiceNeedsModel => 'não baixada';

  @override
  String get voiceEngineOnline => 'online';

  @override
  String get voiceEngineOffline => 'offline';

  @override
  String get micBlocked => 'Microfone bloqueado';

  @override
  String get micNoEngine => 'Voz: sem motor';

  @override
  String get micHearing => 'Ouvindo…';

  @override
  String get micTranscribing => 'Transcrevendo…';

  @override
  String get settingsMicLevelHint =>
      'Fale normalmente — as barras precisam passar da linha para acionar a escuta.';

  @override
  String get settingsContinuousListening => 'Escuta contínua';

  @override
  String get settingsContinuousListeningHint =>
      'Transcreve o microfone e executa cada frase falada como comando';

  @override
  String get settingsSttModel => 'Modelo de voz';

  @override
  String get sttModelTiny => 'tiny — mais rápido';

  @override
  String get sttModelBase => 'base — mais preciso';

  @override
  String get sttModelSmall => 'small — melhor em português';

  @override
  String get sttModelTurbo => 'turbo — mais preciso, maior';

  @override
  String get sttModelAuto => 'auto — maior instalado';

  @override
  String get settingsSttDelay => 'Atraso de fim de fala';

  @override
  String get settingsSttMissing =>
      'Motor de voz não instalado — coloque whisper-cli + um modelo ggml na pasta do app (veja o README). O gatilho de voz fica desligado; o campo de comando continua funcionando.';
}
