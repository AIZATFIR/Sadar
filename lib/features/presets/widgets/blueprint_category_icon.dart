import 'package:flutter/material.dart';

IconData blueprintCategoryIcon(String category) {
  final value = category.toLowerCase();
  if (value.contains('belajar') || value.contains('ujian')) {
    return Icons.menu_book_rounded;
  }
  if (value.contains('kerja')) return Icons.work_outline_rounded;
  if (value.contains('ibadah')) return Icons.self_improvement_rounded;
  if (value.contains('seimbang')) return Icons.schedule_rounded;
  if (value.contains('pemulihan')) return Icons.spa_outlined;
  if (value.contains('rumah')) return Icons.home_outlined;
  return Icons.event_note_outlined;
}
