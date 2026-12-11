import 'package:flutter/material.dart';

/// Displays built-in Material glyph keys as icons and user symbols as text.
class HabitIcon extends StatelessWidget {
  const HabitIcon({
    super.key,
    required this.iconKey,
    this.size = 20,
    this.color,
  });

  final String iconKey;
  final double size;
  final Color? color;

  static const _materialIcons = <String, IconData>{
    'center_focus_strong': Icons.center_focus_strong_rounded,
    'directions_run': Icons.directions_run_rounded,
    'menu_book': Icons.menu_book_rounded,
    'spa': Icons.spa_rounded,
    'language': Icons.language_rounded,
    'edit_note': Icons.edit_note_rounded,
    'groups': Icons.groups_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final icon = _materialIcons[iconKey];
    if (icon != null) {
      return Icon(icon, size: size, color: color);
    }
    return Text(
      iconKey,
      style: TextStyle(fontSize: size, color: color),
      textScaler: TextScaler.noScaling,
    );
  }
}
