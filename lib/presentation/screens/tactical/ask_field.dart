import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../game/domain/lore/lore_entities.dart';
import '../../../game/domain/lore/lore_session.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../providers/lore_providers.dart';
import '../../theme/ava_theme.dart';

/// Height of the capsule; the send button sits inside it with [_kInset] round.
const double _kCapsuleHeight = 46;
const double _kInset = 6;
const double kAskSendSize = _kCapsuleHeight - 2 * _kInset;

/// How long the capsule's border and the send button take to change look.
const Duration _kLookChange = Duration(milliseconds: 160);

/// Main-page input: an addressed utterance ("AVA, toggle gear") runs the
/// normal command/lore pipeline exactly like voice; a bare question goes
/// straight to lore when it's on (`CommandRunner.ask`) — no prefix needed.
/// The message and its reply show up in the chat above.
///
/// A capsule (design B): a spark mark, the field, and the send button
/// inside it on the right, a dim ring while there's nothing to send and
/// filled in the accent once there is. The capsule's border lights in the
/// accent while the field has focus. Looks only change on input, so an
/// idle field draws no frames.
class AskField extends ConsumerStatefulWidget {
  const AskField({super.key});

  @override
  ConsumerState<AskField> createState() => _AskFieldState();
}

class _AskFieldState extends ConsumerState<AskField> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Only the two looks that depend on them: something to send, focus.
    _controller.addListener(_relook);
    _focus.addListener(_relook);
  }

  bool _hasText = false;
  bool _focused = false;

  void _relook() {
    final hasText = _controller.text.trim().isNotEmpty;
    if (hasText != _hasText || _focus.hasFocus != _focused) {
      setState(() {
        _hasText = hasText;
        _focused = _focus.hasFocus;
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    ref.read(commandRunnerProvider.notifier).ask(text);
    _controller.clear();
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final running = ref.watch(commandRunnerProvider).isLoading;
    final instant = MediaQuery.disableAnimationsOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _PendingClarificationChip(),
        AnimatedContainer(
          duration: instant ? Duration.zero : _kLookChange,
          height: _kCapsuleHeight,
          padding: const EdgeInsets.only(left: 18, right: _kInset),
          decoration: BoxDecoration(
            color: AvaTheme.surface,
            borderRadius: BorderRadius.circular(_kCapsuleHeight / 2),
            border: Border.all(color: _focused ? AvaTheme.accent : AvaTheme.fieldBorder),
          ),
          child: Row(
            children: [
              Icon(Icons.auto_awesome_outlined, size: 16, color: AvaTheme.accent),
              const SizedBox(width: 10),
              Expanded(
                child: CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.enter): _submit,
                  },
                  child: TextField(
                    controller: _controller,
                    focusNode: _focus,
                    autofocus: true,
                    cursorColor: AvaTheme.accent,
                    style: const TextStyle(fontSize: 13.5),
                    decoration: InputDecoration(
                      hintText: l10n.devQueryHint,
                      isDense: true,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                    onSubmitted: (_) => _submit(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              AskSendButton(
                ready: _hasText,
                busy: running,
                label: l10n.devQuerySend,
                onPressed: _submit,
                instant: instant,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The round send button inside the capsule: a dim ring with a dim arrow
/// while there's nothing to send ([ready] false), the accent filled with a
/// dark arrow once there is, a small spinner while a turn runs ([busy]).
/// Enter sends too; [label] names it for screen readers.
class AskSendButton extends StatelessWidget {
  const AskSendButton({
    super.key,
    required this.ready,
    required this.busy,
    required this.label,
    required this.onPressed,
    this.instant = false,
  });

  final bool ready;
  final bool busy;
  final String label;
  final VoidCallback onPressed;

  /// Reduced motion: change look at once.
  final bool instant;

  @override
  Widget build(BuildContext context) {
    final lit = ready && !busy;
    return Semantics(
      button: true,
      enabled: lit,
      label: label,
      child: MouseRegion(
        cursor: lit ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          onTap: lit ? onPressed : null,
          child: AnimatedContainer(
            duration: instant ? Duration.zero : _kLookChange,
            width: kAskSendSize,
            height: kAskSendSize,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: lit ? AvaTheme.accent : Colors.transparent,
              border: Border.all(color: lit ? AvaTheme.accent : AvaTheme.fieldBorder),
            ),
            child: busy
                ? SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 1.6, color: AvaTheme.accent),
                  )
                : Icon(Icons.arrow_upward_rounded,
                    size: 18, color: lit ? AvaTheme.bg : AvaTheme.textDim),
          ),
        ),
      ),
    );
  }
}

/// What a pending lore ask is waiting for ("Waiting for: size (1, 3)"), or
/// null when nothing is pending. Shared by the chip above the field and the
/// chat's "still waiting" note.
String? pendingPromptText(AppL10n l10n, LoreSessionState state) =>
    switch (state) {
      AwaitingSlot(:final facet, :final options) =>
        l10n.loreWaitingFor(_facetLabel(facet), options.join(', ')),
      AwaitingLocation() => l10n.loreWaitingForLocation,
      _ => null,
    };

String _facetLabel(Facet f) => switch (f) {
      Facet.size => 'size',
      Facet.grade => 'grade',
      Facet.variant => 'variant',
      Facet.ship => 'ship',
    };

/// The "which size?" follow-up prompt, shown above the field while a lore
/// clarification is pending.
class _PendingClarificationChip extends ConsumerWidget {
  const _PendingClarificationChip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(loreSessionStateProvider);
    final waiting = pendingPromptText(AppL10n.of(context), state);
    if (waiting == null) return const SizedBox.shrink();
    final l10n = AppL10n.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(Icons.help_outline, size: 16, color: AvaTheme.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              waiting,
              style: TextStyle(color: AvaTheme.textDim, fontSize: 12),
            ),
          ),
          TextButton(
            onPressed: () {
              final session = ref.read(loreSessionProvider);
              session.cancel();
              ref.read(loreSessionStateProvider.notifier).sync(session.state);
            },
            child: Text(l10n.loreCancelAction.toUpperCase()),
          ),
        ],
      ),
    );
  }
}
