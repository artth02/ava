import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/actionmaps_locator.dart';
import '../../domain/entities/keybind.dart';
import '../../domain/intent_catalog.dart';
import '../../domain/repositories/keybind_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../../../presentation/providers/app_providers.dart';
import '../../../presentation/theme/ava_theme.dart';
import '../../../presentation/widgets/smooth_scroll.dart';
import '../../../presentation/widgets/soft_scroll_edges.dart';
import '../widgets/keybind_chip.dart';

const _categoryOrder = <String>[
  'flight',
  'power',
  'quantum',
  'combat',
  'scanning',
  'ship',
  'hud',
  'seat',
  'onfoot',
];

/// Merged Commands + Bindings tab: every voice command, grouped by category,
/// each with its on/off toggle (spec §5) and its resolved key — searchable,
/// with the same `actionmaps.xml` source controls the old Bindings tab had,
/// plus per-command key customization.
class CommandsView extends ConsumerWidget {
  const CommandsView({super.key});

  static String categoryLabel(AppL10n l10n, String c) => switch (c) {
        'flight' => l10n.cmdCatFlight,
        'power' => l10n.cmdCatPower,
        'quantum' => l10n.cmdCatQuantum,
        'combat' => l10n.cmdCatCombat,
        'scanning' => l10n.cmdCatScanning,
        'ship' => l10n.cmdCatShip,
        'hud' => l10n.cmdCatHud,
        'seat' => l10n.cmdCatSeat,
        'onfoot' => l10n.cmdCatOnFoot,
        _ => c,
      };

  static bool _matches(IntentSpec s, String catLabel, String query) {
    if (query.isEmpty) return true;
    final q = query.toLowerCase();
    return s.label.toLowerCase().contains(q) ||
        s.bindingIds.any((b) => b.toLowerCase().contains(q)) ||
        catLabel.toLowerCase().contains(q) ||
        s.keywords.any((k) => k.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final enabled = ref.watch(enabledCommandsProvider);
    final keymap = ref.watch(runtimeProvider).value;
    final customOverrides = ref.watch(customKeybindsProvider);
    final filter = ref.watch(keybindFilterProvider);

    final grouped = <String, List<IntentSpec>>{};
    for (final s in kIntentCatalog) {
      grouped.putIfAbsent(s.category, () => []).add(s);
    }
    final cats = [
      ..._categoryOrder.where(grouped.containsKey),
      ...grouped.keys.where((c) => !_categoryOrder.contains(c)),
    ];

    final visible = <(String cat, String label, List<IntentSpec> specs)>[];
    for (final cat in cats) {
      final label = categoryLabel(l10n, cat);
      final specs = grouped[cat]!
          .where((s) => _matches(s, label, filter))
          .toList(growable: false);
      if (specs.isNotEmpty) visible.add((cat, label, specs));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: MediaQuery.paddingOf(context).top),
        const _BindingsSourceBar(),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            decoration: InputDecoration(
              hintText: l10n.searchBindingsHint,
              prefixIcon: const Icon(Icons.search, size: 18),
            ),
            onChanged: (v) =>
                ref.read(keybindFilterProvider.notifier).state = v,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Text(
                l10n.cmdEnabledCount(enabled.length, kIntentCatalog.length),
                style: TextStyle(color: AvaTheme.textDim, fontSize: 11),
              ),
              const Spacer(),
              Switch(
                value: enabled.length == kIntentCatalog.length &&
                    kIntentCatalog.isNotEmpty,
                onChanged: (v) =>
                    ref.read(enabledCommandsProvider.notifier).setAll(v),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          // The rows above already clear the dialog's close button.
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: SoftScrollEdges(
              child: SmoothScroll(child: ListView(
                key: const PageStorageKey('commands-list'),
                padding: const EdgeInsets.only(bottom: 16),
                children: [
                  for (final (cat, label, specs) in visible)
                    _CategorySection(
                      categoryId: cat,
                      categoryLabel: label,
                      specs: specs,
                      enabled: enabled,
                      keymap: keymap,
                      customOverrides: customOverrides,
                    ),
                ],
              )),
            ),
          ),
        ),
      ],
    );
  }
}

class _CategorySection extends ConsumerWidget {
  const _CategorySection({
    required this.categoryId,
    required this.categoryLabel,
    required this.specs,
    required this.enabled,
    required this.keymap,
    required this.customOverrides,
  });

  final String categoryId;
  final String categoryLabel;
  final List<IntentSpec> specs;
  final Set<String> enabled;
  final KeybindRepository? keymap;
  final Map<String, String> customOverrides;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final allOn = specs.every((s) => enabled.contains(s.action));
    final onCount = specs.where((s) => enabled.contains(s.action)).length;

    return ExpansionTile(
      key: PageStorageKey(categoryId),
      initiallyExpanded: true,
      tilePadding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
      childrenPadding: const EdgeInsets.only(left: 28),
      title: Row(
        children: [
          Expanded(
            child: Text(
              categoryLabel.toUpperCase(),
              style: TextStyle(
                  color: AvaTheme.textDim, fontSize: 10, letterSpacing: 2),
            ),
          ),
          Text(
            l10n.cmdEnabledCount(onCount, specs.length),
            style: TextStyle(color: AvaTheme.textDim, fontSize: 10),
          ),
          const SizedBox(width: 8),
          Switch(
            value: allOn,
            onChanged: (v) async {
              final notifier = ref.read(enabledCommandsProvider.notifier);
              for (final s in specs) {
                await notifier.toggle(s.action, v);
              }
            },
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ],
      ),
      children: [
        for (final spec in specs)
          _CommandRow(
            spec: spec,
            on: enabled.contains(spec.action),
            // A macro's rebind dialog customizes only its first/primary
            // bindingId — chaining multiple custom chords per macro step
            // isn't supported by this UI yet.
            bind: keymap?.byAction(spec.bindingIds.first),
            customized: customOverrides.containsKey(spec.bindingIds.first),
            categoryLabel: categoryLabel,
            onChanged: (v) =>
                ref.read(enabledCommandsProvider.notifier).toggle(spec.action, v),
            onTapKey: () => showDialog<void>(
              context: context,
              builder: (_) => _CustomizeKeybindDialog(
                spec: spec,
                currentRaw: customOverrides[spec.bindingIds.first] ??
                    keymap?.byAction(spec.bindingIds.first)?.rawInput ??
                    '',
                hasOverride: customOverrides.containsKey(spec.bindingIds.first),
              ),
            ),
          ),
      ],
    );
  }
}

class _CommandRow extends StatelessWidget {
  const _CommandRow({
    required this.spec,
    required this.on,
    required this.bind,
    required this.customized,
    required this.categoryLabel,
    required this.onChanged,
    required this.onTapKey,
  });

  final IntentSpec spec;
  final bool on;
  final Keybind? bind;
  final bool customized;
  final String categoryLabel;
  final ValueChanged<bool> onChanged;
  final VoidCallback onTapKey;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Switch(
            value: on,
            onChanged: onChanged,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  spec.label,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: on ? null : AvaTheme.textDim,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    _Tag(text: categoryLabel),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        spec.bindingIds.join(' + '),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: AvaTheme.textDim,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (customized) ...[
            _Tag(text: l10n.keybindCustomTag, color: AvaTheme.accent),
            const SizedBox(width: 6),
          ],
          InkWell(
            mouseCursor: AvaTheme.clickable,
            onTap: onTapKey,
            borderRadius: BorderRadius.circular(4),
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: KeybindChip(bind: bind),
            ),
          ),
          KeybindBadge(bind: bind),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: AvaTheme.surfaceHi,
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 9,
          letterSpacing: 0.6,
          color: color ?? AvaTheme.textDim,
        ),
      ),
    );
  }
}

/// Modifier keys tracked while capturing — held, not finalizing, a combo.
final _captureModifiers = <LogicalKeyboardKey, String>{
  LogicalKeyboardKey.altLeft: 'Left Alt',
  LogicalKeyboardKey.altRight: 'Right Alt',
  LogicalKeyboardKey.controlLeft: 'Left Ctrl',
  LogicalKeyboardKey.controlRight: 'Right Ctrl',
  LogicalKeyboardKey.shiftLeft: 'Left Shift',
  LogicalKeyboardKey.shiftRight: 'Right Shift',
};

/// Main (non-modifier) keys a captured combo can end on — exactly the
/// vocabulary `HumanKeyParser` parses and `ScancodeMap` can inject. Escape is
/// deliberately absent so it falls through to the dialog's own dismiss
/// shortcut instead of being bindable.
final _captureMainKeys = <LogicalKeyboardKey, String>{
  LogicalKeyboardKey.keyA: 'A',
  LogicalKeyboardKey.keyB: 'B',
  LogicalKeyboardKey.keyC: 'C',
  LogicalKeyboardKey.keyD: 'D',
  LogicalKeyboardKey.keyE: 'E',
  LogicalKeyboardKey.keyF: 'F',
  LogicalKeyboardKey.keyG: 'G',
  LogicalKeyboardKey.keyH: 'H',
  LogicalKeyboardKey.keyI: 'I',
  LogicalKeyboardKey.keyJ: 'J',
  LogicalKeyboardKey.keyK: 'K',
  LogicalKeyboardKey.keyL: 'L',
  LogicalKeyboardKey.keyM: 'M',
  LogicalKeyboardKey.keyN: 'N',
  LogicalKeyboardKey.keyO: 'O',
  LogicalKeyboardKey.keyP: 'P',
  LogicalKeyboardKey.keyQ: 'Q',
  LogicalKeyboardKey.keyR: 'R',
  LogicalKeyboardKey.keyS: 'S',
  LogicalKeyboardKey.keyT: 'T',
  LogicalKeyboardKey.keyU: 'U',
  LogicalKeyboardKey.keyV: 'V',
  LogicalKeyboardKey.keyW: 'W',
  LogicalKeyboardKey.keyX: 'X',
  LogicalKeyboardKey.keyY: 'Y',
  LogicalKeyboardKey.keyZ: 'Z',
  LogicalKeyboardKey.digit0: '0',
  LogicalKeyboardKey.digit1: '1',
  LogicalKeyboardKey.digit2: '2',
  LogicalKeyboardKey.digit3: '3',
  LogicalKeyboardKey.digit4: '4',
  LogicalKeyboardKey.digit5: '5',
  LogicalKeyboardKey.digit6: '6',
  LogicalKeyboardKey.digit7: '7',
  LogicalKeyboardKey.digit8: '8',
  LogicalKeyboardKey.digit9: '9',
  LogicalKeyboardKey.f1: 'F1',
  LogicalKeyboardKey.f2: 'F2',
  LogicalKeyboardKey.f3: 'F3',
  LogicalKeyboardKey.f4: 'F4',
  LogicalKeyboardKey.f5: 'F5',
  LogicalKeyboardKey.f6: 'F6',
  LogicalKeyboardKey.f7: 'F7',
  LogicalKeyboardKey.f8: 'F8',
  LogicalKeyboardKey.f9: 'F9',
  LogicalKeyboardKey.f10: 'F10',
  LogicalKeyboardKey.f11: 'F11',
  LogicalKeyboardKey.f12: 'F12',
  LogicalKeyboardKey.space: 'Space',
  LogicalKeyboardKey.backspace: 'Backspace',
  LogicalKeyboardKey.enter: 'Enter',
  LogicalKeyboardKey.tab: 'Tab',
  LogicalKeyboardKey.pageUp: 'Page Up',
  LogicalKeyboardKey.pageDown: 'Page Down',
  LogicalKeyboardKey.delete: 'Delete',
  LogicalKeyboardKey.insert: 'Insert',
  LogicalKeyboardKey.arrowUp: 'Up Arrow',
  LogicalKeyboardKey.arrowDown: 'Down Arrow',
  LogicalKeyboardKey.arrowLeft: 'Left Arrow',
  LogicalKeyboardKey.arrowRight: 'Right Arrow',
  LogicalKeyboardKey.bracketLeft: '[',
  LogicalKeyboardKey.bracketRight: ']',
};

class _CustomizeKeybindDialog extends ConsumerStatefulWidget {
  const _CustomizeKeybindDialog({
    required this.spec,
    required this.currentRaw,
    required this.hasOverride,
  });

  final IntentSpec spec;
  final String currentRaw;
  final bool hasOverride;

  @override
  ConsumerState<_CustomizeKeybindDialog> createState() =>
      _CustomizeKeybindDialogState();
}

class _CustomizeKeybindDialogState
    extends ConsumerState<_CustomizeKeybindDialog> {
  /// Windows sends a synthetic Left Ctrl keydown immediately before AltGr
  /// (Right Alt) on this layout — an OS/driver-level quirk, not something
  /// Flutter or this app generates. If Right Alt lands within this window of
  /// a Left Ctrl keydown, treat the pair as AltGr alone rather than a real
  /// Ctrl+Alt chord.
  static const _altGrWindow = Duration(milliseconds: 60);

  late final FocusNode _focusNode;
  final Set<LogicalKeyboardKey> _heldModifiers = {};
  Duration? _controlLeftDownAt;
  String? _captured;
  bool _capturing = false;
  bool _unsupported = false;

  @override
  void initState() {
    super.initState();
    _captured = widget.currentRaw.isEmpty ? null : widget.currentRaw;
    _focusNode = FocusNode();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _startCapture() {
    setState(() {
      _capturing = true;
      _unsupported = false;
      _heldModifiers.clear();
      _controlLeftDownAt = null;
    });
    _focusNode.requestFocus();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!_capturing) return KeyEventResult.ignored;

    final key = event.logicalKey;
    if (_captureModifiers.containsKey(key)) {
      setState(() {
        if (event is KeyDownEvent) {
          if (key == LogicalKeyboardKey.controlLeft) {
            _controlLeftDownAt = event.timeStamp;
          } else if (key == LogicalKeyboardKey.altRight &&
              _controlLeftDownAt != null &&
              event.timeStamp - _controlLeftDownAt! <= _altGrWindow) {
            _heldModifiers.remove(LogicalKeyboardKey.controlLeft);
          }
          _heldModifiers.add(key);
        } else if (event is KeyUpEvent) {
          _heldModifiers.remove(key);
          if (key == LogicalKeyboardKey.controlLeft) _controlLeftDownAt = null;
        }
      });
      return KeyEventResult.handled;
    }

    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final mainLabel = _captureMainKeys[key];
    if (mainLabel == null) {
      setState(() => _unsupported = true);
      return KeyEventResult.handled;
    }

    final parts = [
      for (final mod in _heldModifiers) _captureModifiers[mod]!,
      mainLabel,
    ];
    setState(() {
      _captured = parts.join(' + ');
      _capturing = false;
      _unsupported = false;
      _heldModifiers.clear();
    });
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final (Color badgeColor, String badge) = _unsupported
        ? (AvaTheme.warn, l10n.keybindUnrecognized)
        : _capturing
            ? (
                AvaTheme.accent,
                [
                  for (final mod in _heldModifiers) _captureModifiers[mod]!,
                ].join(' + '),
              )
            : _captured == null
                ? (AvaTheme.textDim, l10n.bindingsUnbound)
                : (AvaTheme.ok, l10n.bindingsInjectable);

    return AlertDialog(
      title: Text(l10n.keybindCustomizeTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.spec.label,
              style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
          const SizedBox(height: 12),
          Focus(
            focusNode: _focusNode,
            onKeyEvent: _onKey,
            child: InkWell(
              mouseCursor: AvaTheme.clickable,
              onTap: _startCapture,
              borderRadius: BorderRadius.circular(6),
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                decoration: BoxDecoration(
                  color: AvaTheme.surfaceHi,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: _capturing ? AvaTheme.accent : Colors.transparent,
                  ),
                ),
                child: Text(
                  _capturing
                      ? l10n.keybindCustomizeHint
                      : (_captured ?? l10n.keybindCustomizeHint),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: _captured == null ? AvaTheme.textDim : null,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(badge.toUpperCase(),
              style:
                  TextStyle(color: badgeColor, fontSize: 11, letterSpacing: 1)),
        ],
      ),
      actions: [
        if (widget.hasOverride)
          TextButton(
            onPressed: () {
              ref
                  .read(customKeybindsProvider.notifier)
                  .set(widget.spec.bindingIds.first, null);
              Navigator.pop(context);
            },
            child: Text(l10n.keybindCustomizeReset),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.keybindCustomizeCancel),
        ),
        FilledButton(
          onPressed: _captured == null
              ? null
              : () {
                  ref
                      .read(customKeybindsProvider.notifier)
                      .set(widget.spec.bindingIds.first, _captured);
                  Navigator.pop(context);
                },
          child: Text(l10n.keybindCustomizeSave),
        ),
      ],
    );
  }
}

class _BindingsSourceBar extends ConsumerWidget {
  const _BindingsSourceBar();

  Future<void> _browse(WidgetRef ref) async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Select your Star Citizen actionmaps.xml',
      type: FileType.custom,
      allowedExtensions: ['xml'],
    );
    final path = files.isEmpty ? null : files.single.path;
    if (path != null) {
      await ref.read(keybindOverridePathProvider.notifier).set(path);
      ref.invalidate(runtimeProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final explicit = ref.watch(keybindOverridePathProvider);
    final auto = ref.watch(keybindAutoDiscoverProvider);
    final active = ref.watch(activeActionmapsPathProvider);
    final discovered = ref.watch(discoveredActionmapsProvider);

    final activePath = active.value;
    final (IconData icon, Color color, String text) = activePath == null
        ? (Icons.folder_off, AvaTheme.textDim, l10n.bindingsUsingDefaults)
        : (
            Icons.description,
            AvaTheme.ok,
            '${_basename(activePath)}'
                '${explicit == null ? _channelSuffix(discovered, activePath) : ' · ${l10n.bindingsManual}'}',
          );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(text,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: color, fontSize: 11)),
              ),
              TextButton(
                onPressed: () => _browse(ref),
                child: Text(l10n.bindingsBrowse.toUpperCase(),
                    style: const TextStyle(fontSize: 10)),
              ),
              if (explicit != null)
                TextButton(
                  onPressed: () async {
                    await ref
                        .read(keybindOverridePathProvider.notifier)
                        .set(null);
                    ref.invalidate(runtimeProvider);
                  },
                  child: Text(l10n.bindingsClear.toUpperCase(),
                      style: const TextStyle(fontSize: 10)),
                ),
              IconButton(
                tooltip: l10n.bindingsRescan,
                iconSize: 15,
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  ref.invalidate(discoveredActionmapsProvider);
                  ref.invalidate(runtimeProvider);
                },
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          Row(
            children: [
              Text(l10n.bindingsAutoDetect.toUpperCase(),
                  style: TextStyle(
                      color: AvaTheme.textDim,
                      fontSize: 10,
                      letterSpacing: 1.2)),
              const SizedBox(width: 6),
              Switch(
                value: auto,
                onChanged: (v) async {
                  await ref
                      .read(keybindAutoDiscoverProvider.notifier)
                      .set(v);
                  ref.invalidate(runtimeProvider);
                },
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              const Spacer(),
              discovered.maybeWhen(
                data: (list) => Text(
                  l10n.bindingsFoundCount(list.length),
                  style: TextStyle(color: AvaTheme.textDim, fontSize: 10),
                ),
                orElse: () => const SizedBox.shrink(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _basename(String path) =>
      path.split(RegExp(r'[/\\]')).where((s) => s.isNotEmpty).last;

  String _channelSuffix(
    AsyncValue<List<ActionmapsFile>> discovered,
    String path,
  ) {
    final list = discovered.value;
    if (list == null) return '';
    for (final f in list) {
      if (f.path == path && f.channel.isNotEmpty) return ' · ${f.channel}';
    }
    return '';
  }
}
