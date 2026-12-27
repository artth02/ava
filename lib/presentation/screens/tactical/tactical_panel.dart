import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../game/presentation/screens/hangar/hangar_screen.dart';
import '../../../game/presentation/screens/live/live_view.dart';
import '../../../game/presentation/screens/loadout/loadout_view.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/chat_providers.dart';
import '../../providers/live_link_provider.dart';
import '../../widgets/ava_state_logo.dart';
import '../../widgets/smooth_scroll.dart';
import 'ask_field.dart';
import 'chat_view.dart';
import 'command_lane.dart';
import 'console_log_view.dart';
import 'reply_control.dart';
import 'reply_toast.dart';
import 'section_dock.dart';

/// Right-hand host panel for the active profile (spec §5): the open section
/// over the dock that picks it (Hangar · Assistant · Live · Loadout · Logs, see
/// [SectionDock]). Every section gets the full height above the dock; the
/// wordmark belongs to the Assistant. Game configuration opens from the
/// game's row in the sidebar; voice settings from the sidebar's Settings row.
class TacticalPanel extends ConsumerWidget {
  const TacticalPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(liveLinkProvider);
    final section = ref.watch(homeSectionProvider);
    // The section runs on under the dock, which shows it through, blurred;
    // the Assistant's ask field stays clear of it.
    return EscapeStopsReply(child: Stack(
      children: [
        Positioned.fill(
          child: switch (section) {
            HomeSection.assistant => const Padding(
                padding: EdgeInsets.only(bottom: kDockHeight),
                child: AssistantSection(),
              ),
            HomeSection.hangar => const _Inset(child: HangarView()),
            HomeSection.live => const _Inset(child: LiveView()),
            HomeSection.loadout => const _Inset(child: LoadoutView()),
            HomeSection.logs => const _Inset(child: ConsoleLogView()),
          },
        ),
        const Positioned(left: 0, right: 0, bottom: 0, child: SectionDock()),
        // A.V.A's replies surface over the other sections, above the dock.
        if (section != HomeSection.assistant)
          const Positioned(
            left: 16,
            right: 16,
            // Its pointer just above the open circle's top (the dock's middle).
            bottom: kDockHeight - 4,
            child: Center(child: ReplyToast()),
          ),
      ],
    ));
  }
}

class _Inset extends StatelessWidget {
  const _Inset({required this.child});

  final Widget child;

  // The dock's height as bottom padding: a scroll view that takes the
  // window's padding (no padding of its own) can scroll its end out from
  // under the dock.
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: MediaQuery.paddingOf(context).copyWith(bottom: kDockHeight),
          ),
          child: child,
        ),
      );
}

/// The Assistant: the wordmark over the command lane and the conversation
/// with A.V.A (see [_AssistantBody]).
class AssistantSection extends StatelessWidget {
  const AssistantSection({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(bottomGap: _kTitleGap),
        Expanded(child: _AssistantBody()),
      ],
    );
  }
}

/// Under the wordmark: the command lane on the left and the conversation as
/// a timeline with the ask field under it, centred with room on both sides
/// (a wide screen doesn't stretch the reading width). Narrower, the
/// conversation moves right beside the lane; narrower still, there is no
/// lane and commands are back in the conversation.
class _AssistantBody extends StatelessWidget {
  const _AssistantBody();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      final beside = _kLaneMargin + _kLaneWidth + _kLaneGap;
      final centred = math.min(_kChatMaxWidth, w - 2 * beside);
      final (double? left, double chatWidth, bool lane) = centred >= _kChatMinWidth
          ? ((w - centred) / 2, centred, true)
          : w - beside - _kLaneMargin >= _kChatMinWidth
              ? (beside, math.min(_kChatMaxWidth, w - beside - _kLaneMargin), true)
              : (null, w - 32, false);

      // The ask field is centred on the panel, over the dock's mic, whatever
      // the chat does: beside the lane it would otherwise sit off to the
      // right. As wide as the chat when the chat is centred, else as wide as
      // the panel allows.
      final fieldWidth = lane && left == (w - chatWidth) / 2
          ? chatWidth
          : math.min(_kChatMaxWidth, w - 2 * (lane ? _kLaneMargin : 16));
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              children: [
                if (lane)
                  const Positioned(
                    left: _kLaneMargin,
                    top: 0,
                    bottom: 0,
                    width: _kLaneWidth + kScrollbarGutter,
                    child: CommandLane(),
                  ),
                Positioned(
                  left: left ?? 16,
                  top: 0,
                  bottom: 0,
                  // The balloons line up with the ask field; the scrollbar
                  // sits past them.
                  width: chatWidth + kScrollbarGutter,
                  child: ChatView(timeline: true, showCommands: !lane),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Center(child: SizedBox(width: fieldWidth, child: const AskField())),
          const SizedBox(height: 14),
        ],
      );
    });
  }
}

const double _kLaneMargin = 36;
const double _kLaneWidth = 300;
const double _kLaneGap = 28;
const double _kChatMaxWidth = 920;
const double _kChatMinWidth = 480;

const double _kLogoSize = 88;

// Vertical rhythm.
const double _kTitleGap = 20; // wordmark -> the conversation

class _Header extends StatelessWidget {
  const _Header({required this.bottomGap});

  final double bottomGap;

  @override
  Widget build(BuildContext context) {
    // The wordmark + tagline set the header height; they shrink to fit rather
    // than overflow on a narrow window.
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, bottomGap),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: AvaStateLogo(
            size: _kLogoSize,
            subtitle: AppL10n.of(context).appTagline,
          ),
        ),
      ),
    );
  }
}
