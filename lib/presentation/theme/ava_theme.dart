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

  static Color get bg => _bg;
  static Color get surface => _surface;
  static Color get dividerLow => _dividerLow;
  static Color get ok => _ok;
  static Color get warn => _warn;
  static Color get danger => _danger;
  static Color get accent => _accent;
  static Color get textDim => _textDim;
  static Color get surfaceHi => _surfaceHi;

  static ThemeData build() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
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
        fontFamily: 'monospace',
      ),
      dividerColor: const Color(0xFF232B38),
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
          borderSide: const BorderSide(color: Color(0xFF2A3342)),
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
