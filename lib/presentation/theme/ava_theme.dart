import 'package:flutter/material.dart';

/// Dark, minimalist "tactical cockpit" theme (spec §5). Single committed look —
/// no light variant.
class AvaTheme {
  const AvaTheme._();

  static const Color _bg = Color(0xFF0C0F13);
  static const Color _surface = Color(0xFF141922);
  static const Color _surfaceHi = Color(0xFF1C232F);
  static const Color _accent = Color(0xFF35E0C8); // HUD cyan
  static const Color _warn = Color(0xFFE0A835);
  static const Color _danger = Color(0xFFE0554E);
  static const Color _ok = Color(0xFF4FE07A);
  static const Color _text = Color(0xFFD7DEE8);
  static const Color _textDim = Color(0xFF8A94A3);
  static const Color _dividerLow = Color(0x33232B38); // same hue, lower opacity
  static const Color _fieldBorder = Color(0xFF2A3342); // a resting field outline

  /// Bundled fonts (pubspec `fonts:`). Inter is the UI font everywhere; the
  /// AVA face is reserved for the home-screen logo wordmark.
  static const String fontFamily = 'Inter';
  static const String logoFontFamily = 'AVA';

  static Color get bg => _bg;
  static Color get surface => _surface;
  static Color get dividerLow => _dividerLow;
  static Color get ok => _ok;
  static Color get warn => _warn;
  static Color get danger => _danger;
  static Color get accent => _accent;
  static Color get textDim => _textDim;
  static Color get text => _text;
  static Color get surfaceHi => _surfaceHi;
  static Color get fieldBorder => _fieldBorder;

  /// Input/field fill on a [surfaceHi] card — one tier lighter, so fields stay
  /// distinct from the card they sit on.
  static Color get fieldOnCard =>
      Color.alphaBlend(const Color(0x0DFFFFFF), _surfaceHi);

  /// Hand pointer on anything clickable (arrow when disabled). Flutter's
  /// Material widgets default to the arrow on desktop, so every clickable
  /// must opt in: component themes below, and `mouseCursor:` on each
  /// `InkWell`/`DropdownButtonFormField`.
  static const MouseCursor clickable = WidgetStateMouseCursor.clickable;

  static final ButtonStyle _clickableButton = ButtonStyle(
    mouseCursor: WidgetStateMouseCursor.clickable,
    splashFactory: InkRipple.splashFactory,
  );

  /// A switch's or slider's halo: none while pressed or dragged (that one
  /// grows from the thumb like a ripple), a faint one for hover and focus.
  static Color _halo(Set<WidgetState> s) {
    if (s.contains(WidgetState.pressed) || s.contains(WidgetState.dragged)) {
      return Colors.transparent;
    }
    if (s.contains(WidgetState.focused)) return _accent.withValues(alpha: 0.1);
    if (s.contains(WidgetState.hovered)) return _accent.withValues(alpha: 0.08);
    return Colors.transparent;
  }

  static ThemeData build() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      // Only real buttons ripple ([_clickableButton]). Anything else (a row, a
      // card, a chip, a menu item) keeps its hover tint, but a press draws
      // nothing: an ink fill ignores the rounded shape over it and shows as a
      // square.
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      switchTheme: SwitchThemeData(
        overlayColor: WidgetStateProperty.resolveWith(_halo),
        mouseCursor: WidgetStateMouseCursor.clickable,
        thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? _text : _textDim),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? _accent.withValues(alpha: 0.55)
                : _surfaceHi),
        trackOutlineColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? Colors.transparent
                : const Color(0xFF2A3342)),
      ),
      sliderTheme: SliderThemeData(
        mouseCursor: WidgetStateMouseCursor.clickable,
        overlayColor: WidgetStateColor.resolveWith(_halo),
      ),
      // Material's default track is the scheme's secondary container, which
      // `ColorScheme.dark` sets equal to `secondary` = the accent: the empty part
      // of a progress bar came out the same colour as the filled part, so it
      // looked full from the first tick and never appeared to move.
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: _accent,
        linearTrackColor: _accent.withValues(alpha: 0.18),
        circularTrackColor: Colors.transparent,
      ),
      textButtonTheme: TextButtonThemeData(style: _clickableButton),
      outlinedButtonTheme: OutlinedButtonThemeData(style: _clickableButton),
      filledButtonTheme: FilledButtonThemeData(style: _clickableButton),
      elevatedButtonTheme: ElevatedButtonThemeData(style: _clickableButton),
      iconButtonTheme: IconButtonThemeData(style: _clickableButton),
      listTileTheme: const ListTileThemeData(
          mouseCursor: WidgetStatePropertyAll(WidgetStateMouseCursor.clickable)),
      popupMenuTheme: const PopupMenuThemeData(
          mouseCursor: WidgetStatePropertyAll(WidgetStateMouseCursor.clickable)),
      scaffoldBackgroundColor: _bg,
      colorScheme: const ColorScheme.dark(
        surface: _surface,
        primary: _accent,
        secondary: _accent,
        error: _danger,
        onSurface: _text,
        onPrimary: Color(0xFF04110F),
      ),
      textTheme: base.textTheme.apply(
        bodyColor: _text,
        displayColor: _text,
        fontFamily: fontFamily,
      ),
      dividerColor: const Color(0xFF232B38),
      // M3 Dividers ignore `dividerColor`; without this they render bright.
      dividerTheme: const DividerThemeData(color: Color(0xFF232B38)),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _surfaceHi,
        hintStyle: const TextStyle(color: _textDim),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: _fieldBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: _accent),
        ),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: _surface,
        indicatorColor: Color(0x2235E0C8),
        selectedIconTheme: IconThemeData(color: _accent),
        unselectedIconTheme: IconThemeData(color: _textDim),
        selectedLabelTextStyle: TextStyle(color: _accent, fontSize: 11),
        unselectedLabelTextStyle: TextStyle(color: _textDim, fontSize: 11),
      ),
    );
  }
}
