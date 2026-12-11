import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'sadar_timer_engine.dart';

class VisibleFocusSession {
  const VisibleFocusSession({
    required this.owner,
    required this.timer,
    required this.togglePause,
  });
  final Object owner;
  final TimerState timer;
  final VoidCallback togglePause;
}

final visibleFocusSessionProvider = StateProvider<VisibleFocusSession?>(
  (ref) => null,
);
