import 'package:flutter/material.dart';

/// A key as it looks on a keyboard, in [color].
class KeyCap extends StatelessWidget {
  const KeyCap({super.key, required this.label, required this.big, required this.color});

  final String label;
  final bool big;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minWidth: big ? 42 : 30),
      padding:
          EdgeInsets.symmetric(horizontal: big ? 14 : 8, vertical: big ? 6 : 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(big ? 9 : 7),
        border: Border.all(color: color.withValues(alpha: 0.55)),
        // A solid offset shadow reads as the keycap's thickness.
        boxShadow: [
          BoxShadow(
              color: color.withValues(alpha: 0.35),
              offset: Offset(0, big ? 3 : 2)),
        ],
      ),
      child: Text(
        label,
        maxLines: 1,
        style: TextStyle(
          fontSize: big ? 20 : 13,
          fontWeight: FontWeight.w700,
          height: 1.1,
        ),
      ),
    );
  }
}
