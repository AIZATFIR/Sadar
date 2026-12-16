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
    'computer': Icons.computer_rounded,
    'fitness_center': Icons.fitness_center_rounded,
    'water_drop': Icons.water_drop_outlined,
    'restaurant': Icons.restaurant_rounded,
    'bolt': Icons.bolt_rounded,
    'timer': Icons.timer_outlined,
    'palette': Icons.palette_outlined,
    'bedtime': Icons.bedtime_outlined,
    'home': Icons.home_outlined,
    'movie': Icons.movie_outlined,
    'music': Icons.music_note_rounded,
    'shopping_cart': Icons.shopping_cart_outlined,
    'cleaning_services': Icons.cleaning_services_rounded,
    'phone': Icons.call_rounded,
    'directions_car': Icons.directions_car_rounded,
    'mic': Icons.mic_none_rounded,
    'mosque': Icons.mosque_rounded,
    'local_cafe': Icons.local_cafe_rounded,
    // Legacy defaults still render as native icons for existing local data.
    '🎯': Icons.center_focus_strong_rounded,
    '📖': Icons.menu_book_rounded,
    '💻': Icons.computer_rounded,
    '🏋️': Icons.fitness_center_rounded,
    '🏃': Icons.directions_run_rounded,
    '🇫🇷': Icons.language_rounded,
    '🧘': Icons.spa_rounded,
    '📚': Icons.menu_book_rounded,
    '✍️': Icons.edit_note_rounded,
    '💧': Icons.water_drop_outlined,
    '🥗': Icons.restaurant_menu_rounded,
    '⚡': Icons.bolt_rounded,
    '⏱️': Icons.timer_outlined,
    '🎙️': Icons.mic_none_rounded,
    '🤝': Icons.groups_rounded,
    '🎨': Icons.palette_outlined,
    '😴': Icons.bedtime_outlined,
    '💆': Icons.spa_rounded,
    '🕊️': Icons.spa_outlined,
    '☕': Icons.local_cafe_rounded,
    '🏠': Icons.home_outlined,
    '🎮': Icons.sports_esports_rounded,
    '🎵': Icons.music_note_rounded,
    '🚗': Icons.directions_car_rounded,
    '📞': Icons.call_rounded,
    '🛒': Icons.shopping_cart_outlined,
    '🧹': Icons.cleaning_services_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final icon = _materialIcons[iconKey];
    if (icon != null) {
      return Icon(icon, size: size, color: color);
    }
    if (iconKey.isEmpty) {
      return Icon(Icons.circle_outlined, size: size, color: color);
    }
    return Text(
      iconKey,
      style: TextStyle(fontSize: size, color: color),
      textScaler: TextScaler.noScaling,
    );
  }
}
