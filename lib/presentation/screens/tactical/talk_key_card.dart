import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../core/platform/hold_key.dart';
import '../../../game/presentation/widgets/key_labels.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/listening_providers.dart';
import '../../theme/ava_theme.dart';
import '../../widgets/key_cap.dart';

/// The push-to-talk key: what it is, whether it is held right now, what else
/// uses it, and CHANGE to press another (a key, or a mouse side button).
class TalkKeyCard extends ConsumerStatefulWidget {
  const TalkKeyCard({super.key});

  @override
  ConsumerState<TalkKeyCard> createState() => _TalkKeyCardState();
}

class _TalkKeyCardState extends ConsumerState<TalkKeyCard> {
  final _focus = FocusNode(debugLabel: 'talk key');
  late final StateController<bool> _choosing =
      ref.read(choosingTalkKeyProvider.notifier);

  /// Left Ctrl went down and may be the start of AltGr: Windows sends one
  /// ahead of it on layouts that have the key.
  bool _ctrlDown = false;

  @override
  void initState() {
    super.initState();
    _choosing; // read while the widget is alive: dispose can't
    _focus.addListener(() {
      if (!_focus.hasFocus && _choosing.state) _stop();
    });
  }

  @override
  void dispose() {
    _watchMouse(false);
    _focus.dispose();
    // Closed while choosing. Not inside dispose: providers can't change there.
    final choosing = _choosing;
    Future<void>.microtask(() {
      if (choosing.mounted) choosing.state = false;
    });
    super.dispose();
  }

  bool _watchingMouse = false;

  void _watchMouse(bool on) {
    if (on == _watchingMouse) return;
    _watchingMouse = on;
    final router = GestureBinding.instance.pointerRouter;
    on ? router.addGlobalRoute(_onPointer) : router.removeGlobalRoute(_onPointer);
  }

  void _start() {
    _ctrlDown = false;
    _choosing.state = true;
    _focus.requestFocus();
    _watchMouse(true);
  }

  void _stop() {
    _watchMouse(false);
    _choosing.state = false;
    _focus.unfocus();
  }

  Future<void> _choose(HoldKey key) async {
    await ref.read(talkKeyProvider.notifier).set(key);
    if (mounted) _stop();
  }

  void _onPointer(PointerEvent e) {
    if (e is! PointerDownEvent) return;
    final token = switch (e.buttons) {
      kMiddleMouseButton => 'mouse3',
      kBackMouseButton => 'mouse4',
      kForwardMouseButton => 'mouse5',
      _ => null,
    };
    if (token != null) _choose(HoldKey(token: token, label: keyLabel(token)));
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (!_choosing.state) return KeyEventResult.ignored;
    final physical = e.physicalKey;
    if (physical == PhysicalKeyboardKey.controlLeft) {
      if (e is KeyDownEvent) _ctrlDown = true;
      if (e is KeyUpEvent && _ctrlDown) _choose(_keyFrom(e, 'lctrl'));
      return KeyEventResult.handled;
    }
    if (e is! KeyDownEvent) return KeyEventResult.handled;
    if (physical == PhysicalKeyboardKey.escape) {
      _stop();
      return KeyEventResult.handled;
    }
    final token = kTalkKeyTokens[physical];
    if (token != null) {
      _ctrlDown = false;
      _choose(_keyFrom(e, token));
    }
    return KeyEventResult.handled;
  }

  /// Named as printed on this keyboard when it is one character; keys with a
  /// name ("Right Ctrl", "Num 7") use ours.
  static HoldKey _keyFrom(KeyEvent e, String token) {
    final printed = e.logicalKey.keyLabel.trim();
    final own = token.startsWith('np_') || printed.length != 1;
    return HoldKey(token: token, label: own ? keyLabel(token) : printed.toUpperCase());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final key = ref.watch(talkKeyProvider);
    final choosing = ref.watch(choosingTalkKeyProvider);
    final held = ref.watch(talkHeldProvider);
    final conflicts = ref.watch(talkKeyConflictsProvider);
    final dim = TextStyle(color: AvaTheme.textDim, fontSize: 12);

    final (title, subtitle) = choosing
        ? (l10n.talkKeyPressTitle, l10n.talkKeyPressHint)
        : held
            ? (l10n.talkKeyHeldTitle, l10n.talkKeyHeldHint)
            : (l10n.talkKeyTitle, l10n.talkKeyHint);

    return Focus(
      focusNode: _focus,
      onKeyEvent: _onKey,
      child: Material(
        color: AvaTheme.fieldOnCard,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 160),
                    child: IntrinsicWidth(
                      child: KeyCap(
                        label: choosing ? l10n.talkKeyPressCap : key.label,
                        big: !choosing,
                        color: choosing || held ? AvaTheme.accent : AvaTheme.textDim,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: const TextStyle(fontSize: 14)),
                        const SizedBox(height: 2),
                        Text(subtitle, style: dim),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: choosing ? _stop : _start,
                    child: Text(
                      (choosing ? l10n.talkKeyCancel : l10n.voiceChange).toUpperCase(),
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                ],
              ),
              if (conflicts.isNotEmpty && !choosing) ...[
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.warning_amber_rounded, size: 15, color: AvaTheme.warn),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.talkKeyConflict(
                          conflicts.take(_kNamed).join(', '),
                          conflicts.length > _kNamed ? conflicts.length - _kNamed : 0,
                        ),
                        style: TextStyle(color: AvaTheme.warn, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static const _kNamed = 2;
}

/// Every key that can be the talk key, by where it sits on the keyboard, as
/// `ScancodeMap` names it. Esc is left out: it cancels choosing.
final kTalkKeyTokens = <PhysicalKeyboardKey, String>{
  PhysicalKeyboardKey.keyA: 'a', PhysicalKeyboardKey.keyB: 'b',
  PhysicalKeyboardKey.keyC: 'c', PhysicalKeyboardKey.keyD: 'd',
  PhysicalKeyboardKey.keyE: 'e', PhysicalKeyboardKey.keyF: 'f',
  PhysicalKeyboardKey.keyG: 'g', PhysicalKeyboardKey.keyH: 'h',
  PhysicalKeyboardKey.keyI: 'i', PhysicalKeyboardKey.keyJ: 'j',
  PhysicalKeyboardKey.keyK: 'k', PhysicalKeyboardKey.keyL: 'l',
  PhysicalKeyboardKey.keyM: 'm', PhysicalKeyboardKey.keyN: 'n',
  PhysicalKeyboardKey.keyO: 'o', PhysicalKeyboardKey.keyP: 'p',
  PhysicalKeyboardKey.keyQ: 'q', PhysicalKeyboardKey.keyR: 'r',
  PhysicalKeyboardKey.keyS: 's', PhysicalKeyboardKey.keyT: 't',
  PhysicalKeyboardKey.keyU: 'u', PhysicalKeyboardKey.keyV: 'v',
  PhysicalKeyboardKey.keyW: 'w', PhysicalKeyboardKey.keyX: 'x',
  PhysicalKeyboardKey.keyY: 'y', PhysicalKeyboardKey.keyZ: 'z',
  PhysicalKeyboardKey.digit0: '0', PhysicalKeyboardKey.digit1: '1',
  PhysicalKeyboardKey.digit2: '2', PhysicalKeyboardKey.digit3: '3',
  PhysicalKeyboardKey.digit4: '4', PhysicalKeyboardKey.digit5: '5',
  PhysicalKeyboardKey.digit6: '6', PhysicalKeyboardKey.digit7: '7',
  PhysicalKeyboardKey.digit8: '8', PhysicalKeyboardKey.digit9: '9',
  PhysicalKeyboardKey.f1: 'f1', PhysicalKeyboardKey.f2: 'f2',
  PhysicalKeyboardKey.f3: 'f3', PhysicalKeyboardKey.f4: 'f4',
  PhysicalKeyboardKey.f5: 'f5', PhysicalKeyboardKey.f6: 'f6',
  PhysicalKeyboardKey.f7: 'f7', PhysicalKeyboardKey.f8: 'f8',
  PhysicalKeyboardKey.f9: 'f9', PhysicalKeyboardKey.f10: 'f10',
  PhysicalKeyboardKey.f11: 'f11', PhysicalKeyboardKey.f12: 'f12',
  PhysicalKeyboardKey.minus: 'minus', PhysicalKeyboardKey.equal: 'equals',
  PhysicalKeyboardKey.backspace: 'backspace', PhysicalKeyboardKey.tab: 'tab',
  PhysicalKeyboardKey.bracketLeft: 'lbracket',
  PhysicalKeyboardKey.bracketRight: 'rbracket',
  PhysicalKeyboardKey.enter: 'enter', PhysicalKeyboardKey.space: 'space',
  PhysicalKeyboardKey.semicolon: 'semicolon',
  PhysicalKeyboardKey.quote: 'apostrophe',
  PhysicalKeyboardKey.backquote: 'grave',
  PhysicalKeyboardKey.backslash: 'backslash',
  PhysicalKeyboardKey.comma: 'comma', PhysicalKeyboardKey.period: 'period',
  PhysicalKeyboardKey.slash: 'slash',
  PhysicalKeyboardKey.capsLock: 'capslock',
  PhysicalKeyboardKey.numLock: 'numlock',
  PhysicalKeyboardKey.scrollLock: 'scrolllock',
  PhysicalKeyboardKey.controlLeft: 'lctrl',
  PhysicalKeyboardKey.controlRight: 'rctrl',
  PhysicalKeyboardKey.shiftLeft: 'lshift',
  PhysicalKeyboardKey.shiftRight: 'rshift',
  PhysicalKeyboardKey.altLeft: 'lalt', PhysicalKeyboardKey.altRight: 'ralt',
  PhysicalKeyboardKey.arrowUp: 'up', PhysicalKeyboardKey.arrowDown: 'down',
  PhysicalKeyboardKey.arrowLeft: 'left', PhysicalKeyboardKey.arrowRight: 'right',
  PhysicalKeyboardKey.home: 'home', PhysicalKeyboardKey.end: 'end',
  PhysicalKeyboardKey.pageUp: 'pageup', PhysicalKeyboardKey.pageDown: 'pagedown',
  PhysicalKeyboardKey.insert: 'insert', PhysicalKeyboardKey.delete: 'delete',
  PhysicalKeyboardKey.numpad0: 'np_0', PhysicalKeyboardKey.numpad1: 'np_1',
  PhysicalKeyboardKey.numpad2: 'np_2', PhysicalKeyboardKey.numpad3: 'np_3',
  PhysicalKeyboardKey.numpad4: 'np_4', PhysicalKeyboardKey.numpad5: 'np_5',
  PhysicalKeyboardKey.numpad6: 'np_6', PhysicalKeyboardKey.numpad7: 'np_7',
  PhysicalKeyboardKey.numpad8: 'np_8', PhysicalKeyboardKey.numpad9: 'np_9',
  PhysicalKeyboardKey.numpadAdd: 'np_add',
  PhysicalKeyboardKey.numpadSubtract: 'np_subtract',
  PhysicalKeyboardKey.numpadMultiply: 'np_multiply',
  PhysicalKeyboardKey.numpadDivide: 'np_divide',
  PhysicalKeyboardKey.numpadDecimal: 'np_period',
  PhysicalKeyboardKey.numpadEnter: 'np_enter',
};
