import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../game/domain/lore/lore_entities.dart';
import '../../../game/domain/lore/lore_session.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../providers/lore_providers.dart';
import '../../theme/ava_theme.dart';

/// Main-page input: an addressed utterance ("AVA, toggle gear") runs the
/// normal command/lore pipeline exactly like voice; a bare question goes
/// straight to lore when it's on (`CommandRunner.ask`) — no prefix needed.
/// The message and its reply show up in the chat above.
class AskField extends ConsumerStatefulWidget {
  const AskField({super.key});

  @override
  ConsumerState<AskField> createState() => _AskFieldState();
}

class _AskFieldState extends ConsumerState<AskField> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _PendingClarificationChip(),
        Row(
          children: [
            Expanded(
              child: CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.enter): _submit,
                },
                child: TextField(
                  controller: _controller,
                  focusNode: _focus,
                  autofocus: true,
                  decoration: InputDecoration(hintText: l10n.devQueryHint),
                  onSubmitted: (_) => _submit(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: running ? null : _submit,
              child: Text(l10n.devQuerySend.toUpperCase()),
            ),
          ],
        ),
      ],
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
