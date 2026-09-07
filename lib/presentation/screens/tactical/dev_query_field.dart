import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';

/// Dev entry point for Layer 1 — types a transcript straight into the pipeline
/// (stands in for STT until the mic increment lands).
class DevQueryField extends ConsumerStatefulWidget {
  const DevQueryField({super.key});

  @override
  ConsumerState<DevQueryField> createState() => _DevQueryFieldState();
}

class _DevQueryFieldState extends ConsumerState<DevQueryField> {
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
    ref.read(commandRunnerProvider.notifier).run(text);
    _controller.clear();
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final running = ref.watch(commandRunnerProvider).isLoading;

    return Row(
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
    );
  }
}
