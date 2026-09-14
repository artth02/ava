import 'package:flutter/material.dart';

import '../../../presentation/theme/ava_theme.dart';
import '../../domain/entities/game_profile.dart';

/// Generic fallback when a profile has no curated [GameProfile.initials]:
/// the first letter of up to the first two words of [displayName].
String _guessInitials(String displayName) {
  final words = displayName.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  final letters = words.take(2).map((w) => w[0].toUpperCase()).join();
  return letters.isEmpty ? '?' : letters;
}

/// A game's icon — its bundled artwork when [GameProfile.iconAssetPath] is
/// set, else a curated or guessed initials badge.
class GameIcon extends StatelessWidget {
  const GameIcon({super.key, required this.profile, this.size = 32});

  final GameProfile profile;
  final double size;

  @override
  Widget build(BuildContext context) {
    final path = profile.iconAssetPath;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.25),
      child: Container(
        width: size,
        height: size,
        color: AvaTheme.surfaceHi,
        alignment: Alignment.center,
        child: path == null
            ? Text(
                profile.initials ?? _guessInitials(profile.displayName),
                style: TextStyle(
                  color: AvaTheme.accent,
                  fontWeight: FontWeight.w700,
                  fontSize: size * 0.36,
                  letterSpacing: 0.5,
                ),
              )
            : Padding(
                padding: EdgeInsets.all(size * 0.16),
                child: Image.asset(path, fit: BoxFit.contain),
              ),
      ),
    );
  }
}
