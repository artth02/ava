import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers/chat_providers.dart';
import '../../providers/listening_providers.dart';
import '../../theme/ava_theme.dart';
import '../../widgets/ava_voice_bars.dart';
import '../../widgets/mic_state.dart';

/// The main page's foot: Hangar · Loadout · the Assistant orb · Logs · what
/// the mic is doing. The orb carries the voice bars, so A.V.A's listening is
/// in view whatever section is open; it rises above the bar's top line.
class SectionDock extends ConsumerWidget {
  const SectionDock({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppL10n.of(context);
    final section = ref.watch(homeSectionProvider);
    void go(HomeSection s) => ref.read(homeSectionProvider.notifier).state = s;

    Widget slot(HomeSection s, IconData icon, String label) => _DockSlot(
          icon: icon,
          label: label,
          selected: section == s,
          onTap: () => go(s),
        );

    return SizedBox(
      height: kDockHeight,
      child: Stack(
        children: [
          // The bar: the orb's upper part stands above its top line.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: kDockHeight - _kOrbRise,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AvaTheme.surface, AvaTheme.bg.withValues(alpha: 0.6)],
                ),
                border: Border(top: BorderSide(color: _kLine)),
              ),
            ),
          ),
          Positioned.fill(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                slot(HomeSection.hangar, Icons.warehouse_outlined, l10n.hangarTab),
                const SizedBox(width: 8),
                slot(HomeSection.loadout, Icons.accessibility_new_rounded,
                    l10n.loadoutTab),
                const SizedBox(width: 18),
                _AssistantOrb(
                  label: l10n.assistantSection,
                  selected: section == HomeSection.assistant,
                  onTap: () => go(HomeSection.assistant),
                ),
                const SizedBox(width: 18),
                slot(HomeSection.logs, Icons.terminal_rounded, l10n.tacticalConsole),
                const SizedBox(width: 8),
                const _MicSlot(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The dock's full height, the orb's rise above the bar included.
const double kDockHeight = 104;
const double _kOrbRise = 24;
const double _kOrbSize = 88;
const double _kSlotWidth = 104;
const double _kSlotHeight = 62;
const double _kSlotBottom = 9; // a slot's gap to the window's foot
final Color _kLine = AvaTheme.textDim.withValues(alpha: 0.16);

class _DockSlot extends StatelessWidget {
  const _DockSlot({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AvaTheme.accent : AvaTheme.textDim;
    return Padding(
      padding: const EdgeInsets.only(bottom: _kSlotBottom),
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? AvaTheme.surfaceHi : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            mouseCursor: AvaTheme.clickable,
            onTap: onTap,
            child: SizedBox(
              width: _kSlotWidth,
              height: _kSlotHeight,
              child: Stack(
                children: [
                  if (selected)
                    Align(
                      alignment: Alignment.topCenter,
                      child: Container(width: 28, height: 2, color: AvaTheme.accent),
                    ),
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 20, color: color),
                        const SizedBox(height: 6),
                        Text(
                          label.toUpperCase(),
                          style: TextStyle(
                            color: color,
                            fontSize: 10.5,
                            letterSpacing: 1.4,
                            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The Assistant's button: a ring round the voice bars, lit when the
/// Assistant is open. No word inside: the bars get the room ([label] is
/// for screen readers).
class _AssistantOrb extends StatelessWidget {
  const _AssistantOrb(
      {required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ring = CircleBorder(
      side: BorderSide(
        color: selected ? AvaTheme.accent : AvaTheme.accent.withValues(alpha: 0.55),
        width: selected ? 2.5 : 1.5,
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(color: AvaTheme.surface, spreadRadius: 6),
              if (selected)
                BoxShadow(
                  color: AvaTheme.accent.withValues(alpha: 0.3),
                  blurRadius: 26,
                  spreadRadius: 6,
                ),
            ],
          ),
          child: Material(
            color: selected ? AvaTheme.surfaceHi : AvaTheme.surface,
            shape: ring,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              mouseCursor: AvaTheme.clickable,
              customBorder: ring,
              onTap: onTap,
              child: const SizedBox.square(
                dimension: _kOrbSize,
                child: Center(child: AvaVoiceBars.compact(size: 36)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What the mic is doing, beside the sections (the sidebar's status block
/// says it too, but the sidebar can be collapsed).
class _MicSlot extends ConsumerWidget {
  const _MicSlot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mic = micStateOf(ref.watch(voicePipelineProvider), AppL10n.of(context));
    return Padding(
      padding: const EdgeInsets.only(bottom: _kSlotBottom),
      child: SizedBox(
        width: _kSlotWidth,
        height: _kSlotHeight,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(mic.icon, size: 18, color: mic.color),
            const SizedBox(height: 6),
            Text(
              mic.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AvaTheme.textDim, fontSize: 10.5),
            ),
          ],
        ),
      ),
    );
  }
}
