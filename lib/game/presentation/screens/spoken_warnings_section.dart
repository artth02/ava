import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../presentation/providers/spoken_warning_kinds_provider.dart';
import '../../../presentation/providers/spoken_warnings_provider.dart';
import '../../../presentation/providers/voice_providers.dart';
import '../../../presentation/theme/ava_theme.dart';
import '../../domain/telemetry/warning_kinds.dart';

/// "Spoken warnings": the switch, then every warning by group. One group is
/// open at a time; its rows each have a switch and a play button, and a group's
/// own switch sets all of its warnings.
class SpokenWarningsSection extends ConsumerStatefulWidget {
  const SpokenWarningsSection({super.key});

  @override
  ConsumerState<SpokenWarningsSection> createState() => _SpokenWarningsSectionState();
}

class _SpokenWarningsSectionState extends ConsumerState<SpokenWarningsSection> {
  WarningGroup? _open = WarningGroup.ship;

  void _hear(String line) => ref.read(confirmationSpeakerProvider).speak(line);

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final enabled = ref.watch(spokenWarningsEnabledProvider);
    final on = ref.watch(spokenWarningKindsProvider);
    final canHear = ref.watch(ttsCapabilitiesProvider).value?.canSpeak(ref.watch(selectedVoiceProvider)) ?? false;
    final kinds = ref.read(spokenWarningKindsProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.liveWarningsTitle, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                  Text(l10n.liveWarningsSubtitle, style: TextStyle(color: AvaTheme.textDim, fontSize: 12)),
                ],
              ),
            ),
            if (enabled) ...[
              const SizedBox(width: 12),
              OutlinedButton(
                onPressed: canHear ? () => _hear(WarningKind.shields.sample) : null,
                child: Text(l10n.liveWarningsSample),
              ),
            ],
            const SizedBox(width: 8),
            Switch(
              value: enabled,
              onChanged: (value) => ref.read(spokenWarningsEnabledProvider.notifier).set(value),
            ),
          ],
        ),
        if (enabled) ...[
          const SizedBox(height: 6),
          for (final group in WarningGroup.values)
            _Group(
              group: group,
              open: _open == group,
              on: on,
              canHear: canHear,
              onToggleOpen: () => setState(() => _open = _open == group ? null : group),
              onSetGroup: (value) => kinds.set(WarningKind.inGroup(group), on: value),
              onSet: (kind, value) => kinds.set([kind], on: value),
              onHear: _hear,
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.liveWarningsCount(on.length, WarningKind.values.length),
                  style: TextStyle(color: AvaTheme.textDim, fontSize: 12),
                ),
              ),
              OutlinedButton(
                onPressed: on.length == WarningKind.values.length ? null : kinds.reset,
                child: Text(l10n.liveWarningsReset),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

String _groupName(AppL10n l10n, WarningGroup group) => switch (group) {
      WarningGroup.ship => l10n.liveShip,
      WarningGroup.pilot => l10n.liveYou,
      WarningGroup.surroundings => l10n.liveSurroundings,
    };

String _kindName(AppL10n l10n, WarningKind kind) => switch (kind) {
      WarningKind.missile => l10n.liveWarnMissile,
      WarningKind.takingFire => l10n.liveKindTakingFire,
      WarningKind.shields => l10n.liveShields,
      WarningKind.hull => l10n.liveHull,
      WarningKind.countermeasures => l10n.liveKindCountermeasures,
      WarningKind.fuel => l10n.liveKindFuel,
      WarningKind.systemFaults => l10n.liveKindSystemFaults,
      WarningKind.trip => l10n.liveKindTrip,
      WarningKind.noAir => l10n.liveKindNoAir,
      WarningKind.oxygen => l10n.liveOxygen,
      WarningKind.health => l10n.liveHealth,
      WarningKind.needs => l10n.liveKindNeeds,
      WarningKind.crimeStat => l10n.liveKindCrimeStat,
      WarningKind.weather => l10n.liveKindWeather,
      WarningKind.radiation => l10n.liveRadiation,
      WarningKind.destination => l10n.liveKindDestination,
    };

class _Group extends StatelessWidget {
  const _Group({
    required this.group,
    required this.open,
    required this.on,
    required this.canHear,
    required this.onToggleOpen,
    required this.onSetGroup,
    required this.onSet,
    required this.onHear,
  });

  final WarningGroup group;
  final bool open;
  final Set<WarningKind> on;
  final bool canHear;
  final VoidCallback onToggleOpen;
  final ValueChanged<bool> onSetGroup;
  final void Function(WarningKind kind, bool value) onSet;
  final ValueChanged<String> onHear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final kinds = WarningKind.inGroup(group);
    final count = kinds.where(on.contains).length;
    final state = count == 0
        ? _SwitchState.off
        : count == kinds.length
            ? _SwitchState.on
            : _SwitchState.some;
    final summary = [
      l10n.liveWarningsGroupCount(count, kinds.length),
      // A folded group still says which of its warnings are off.
      if (!open)
        for (final kind in kinds)
          if (!on.contains(kind)) l10n.liveWarningsOff(_kindName(l10n, kind)),
    ].join(' · ');
    final hairline = Colors.white.withValues(alpha: 0.06);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: onToggleOpen,
          child: DecoratedBox(
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AvaTheme.fieldBorder))),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                spacing: 8,
                children: [
                  Icon(open ? Icons.expand_more : Icons.chevron_right, size: 16, color: AvaTheme.textDim),
                  Text(
                    _groupName(l10n, group),
                    style: TextStyle(color: AvaTheme.accent, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  Expanded(
                    child: Text(
                      summary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AvaTheme.textDim, fontSize: 11),
                    ),
                  ),
                  _MiniSwitch(
                    state,
                    key: ValueKey('switch-group-${group.name}'),
                    onChanged: () => onSetGroup(state != _SwitchState.on),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (open)
          for (final kind in kinds)
            DecoratedBox(
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: hairline))),
              child: Padding(
                padding: const EdgeInsets.only(left: 24, top: 6, bottom: 6),
                child: _Row(
                  kind: kind,
                  on: on.contains(kind),
                  canHear: canHear,
                  onChanged: (value) => onSet(kind, value),
                  onHear: () => onHear(kind.sample),
                ),
              ),
            ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.kind,
    required this.on,
    required this.canHear,
    required this.onChanged,
    required this.onHear,
  });

  final WarningKind kind;
  final bool on;
  final bool canHear;
  final ValueChanged<bool> onChanged;
  final VoidCallback onHear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final muted = AvaTheme.textDim.withValues(alpha: 0.55);
    return Row(
      spacing: 10,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                spacing: 8,
                children: [
                  Flexible(
                    child: Text(
                      _kindName(l10n, kind),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: on ? AvaTheme.text : muted),
                    ),
                  ),
                  if (kind.urgent)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: AvaTheme.warn.withValues(alpha: 0.4)),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(l10n.liveWarningsUrgent, style: TextStyle(color: AvaTheme.warn, fontSize: 10)),
                      ),
                    ),
                ],
              ),
              Text(
                l10n.liveWarningsExample(kind.sample),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: on ? AvaTheme.textDim : muted, fontSize: 11),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: canHear ? onHear : null,
          tooltip: l10n.liveWarningsHear,
          icon: const Icon(Icons.play_arrow, size: 14),
          color: AvaTheme.text,
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints.tightFor(width: 26, height: 26),
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(side: BorderSide(color: AvaTheme.fieldBorder)),
        ),
        _MiniSwitch(
          on ? _SwitchState.on : _SwitchState.off,
          key: ValueKey('switch-${kind.name}'),
          onChanged: () => onChanged(!on),
        ),
      ],
    );
  }
}

enum _SwitchState { off, some, on }

/// The settings switch, small, with a middle position for a group holding some
/// warnings on.
class _MiniSwitch extends StatelessWidget {
  const _MiniSwitch(this.state, {super.key, required this.onChanged});

  final _SwitchState state;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final lit = state != _SwitchState.off;
    return Semantics(
      toggled: state == _SwitchState.on,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onChanged,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 34,
            height: 19,
            decoration: BoxDecoration(
              color: switch (state) {
                _SwitchState.on => AvaTheme.accent.withValues(alpha: 0.55),
                _SwitchState.some => AvaTheme.accent.withValues(alpha: 0.28),
                _SwitchState.off => AvaTheme.surfaceHi,
              },
              border: Border.all(color: lit ? Colors.transparent : AvaTheme.fieldBorder),
              borderRadius: BorderRadius.circular(10),
            ),
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 120),
              alignment: switch (state) {
                _SwitchState.on => Alignment.centerRight,
                _SwitchState.some => Alignment.center,
                _SwitchState.off => Alignment.centerLeft,
              },
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: state == _SwitchState.on ? AvaTheme.text : AvaTheme.textDim,
                  ),
                  child: const SizedBox.square(dimension: 13),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
