import 'package:flutter/painting.dart';

import '../providers/ava_state_provider.dart';
import '../theme/ava_theme.dart';

/// Colour of the wordmark and the voice bars for a visual state: green for a
/// good outcome (and while hearing), red/yellow for failures, cyan otherwise.
Color avaStateColor(AvaVisualState state, AvaOutcomeColor? outcome) =>
    switch (state) {
      AvaVisualState.executed => switch (outcome) {
          AvaOutcomeColor.red => AvaTheme.danger,
          AvaOutcomeColor.yellow => AvaTheme.warn,
          AvaOutcomeColor.green || null => AvaTheme.ok,
        },
      AvaVisualState.listening => AvaTheme.ok,
      AvaVisualState.processing ||
      AvaVisualState.speaking ||
      AvaVisualState.idle =>
        AvaTheme.accent,
    };
