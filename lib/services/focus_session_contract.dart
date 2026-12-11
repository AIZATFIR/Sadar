/// Focus Session Contract (v1)
/// As specified in PRD 3 Section 2, Section 35, and Section 84.
///
/// Provides a versioned, decoupled integration boundary between
/// Sadar and Focus Clock without circular or tightly coupled imports.
library;

import 'package:uuid/uuid.dart';

class FocusSessionRequest {
  final int habitId;
  final String title;
  final int targetMinutes;
  final DateTime requestedAt;
  final String sessionId;
  final String? callbackUrl;

  const FocusSessionRequest({
    required this.habitId,
    required this.title,
    required this.targetMinutes,
    required this.requestedAt,
    this.sessionId = '',
    this.callbackUrl,
  });

  Map<String, dynamic> toJson() => {
    'version': FocusSessionContract.version,
    'habitId': habitId,
    'title': title,
    'targetMinutes': targetMinutes,
    'requestedAt': requestedAt.toIso8601String(),
    'sessionId': sessionId,
    'callbackUrl': callbackUrl,
  };

  factory FocusSessionRequest.fromJson(Map<String, dynamic> json) {
    return FocusSessionRequest(
      habitId: json['habitId'] as int? ?? 0,
      title: json['title'] as String? ?? '',
      targetMinutes: json['targetMinutes'] as int? ?? 20,
      requestedAt:
          DateTime.tryParse(json['requestedAt'] as String? ?? '') ??
          DateTime.now(),
      sessionId: json['sessionId'] as String? ?? '',
      callbackUrl: json['callbackUrl'] as String?,
    );
  }
}

class FocusSessionResult {
  final String sessionId;
  final int habitId;
  final DateTime startedAt;
  final DateTime endedAt;
  final int actualDurationMinutes;
  final String status; // 'completed', 'cancelled', 'interrupted'

  const FocusSessionResult({
    required this.sessionId,
    required this.habitId,
    required this.startedAt,
    required this.endedAt,
    required this.actualDurationMinutes,
    required this.status,
  });

  bool get isCompleted => status == 'completed';

  Map<String, dynamic> toJson() => {
    'version': FocusSessionContract.version,
    'sessionId': sessionId,
    'habitId': habitId,
    'startedAt': startedAt.toIso8601String(),
    'endedAt': endedAt.toIso8601String(),
    'actualDurationMinutes': actualDurationMinutes,
    'status': status,
  };

  factory FocusSessionResult.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    return FocusSessionResult(
      sessionId: json['sessionId'] as String? ?? '',
      habitId: json['habitId'] as int? ?? 0,
      startedAt: DateTime.tryParse(json['startedAt'] as String? ?? '') ?? now,
      endedAt: DateTime.tryParse(json['endedAt'] as String? ?? '') ?? now,
      actualDurationMinutes: json['actualDurationMinutes'] as int? ?? 0,
      status: json['status'] as String? ?? 'completed',
    );
  }
}

class FocusSessionContract {
  static const String version = 'v1';
  static const String schemeFocusClock = 'focusclock';
  static const String schemeSadar = 'sadar';

  /// Generates URI for launching a Focus Clock session from Sadar
  static Uri buildFocusClockUri(FocusSessionRequest request) {
    return Uri(
      scheme: schemeFocusClock,
      host: 'timer',
      queryParameters: {
        'version': version,
        'habitId': request.habitId.toString(),
        'title': request.title,
        'minutes': request.targetMinutes.toString(),
        'timestamp': request.requestedAt.millisecondsSinceEpoch.toString(),
        'sessionId': request.sessionId.isEmpty
            ? const Uuid().v4()
            : request.sessionId,
        'callback': request.callbackUrl ?? 'sadar://completed',
      },
    );
  }

  /// Parses an incoming Focus Clock URI
  static FocusSessionRequest? parseFocusClockUri(Uri uri) {
    if (uri.scheme != schemeFocusClock || uri.host != 'timer') return null;
    if (uri.queryParameters['version'] != version) return null;
    final habitId = int.tryParse(uri.queryParameters['habitId'] ?? '');
    final title = uri.queryParameters['title'] ?? '';
    final minutes = int.tryParse(
      uri.queryParameters['minutes'] ?? uri.queryParameters['duration'] ?? '',
    );
    final ts = int.tryParse(uri.queryParameters['timestamp'] ?? '');
    final sessionId = uri.queryParameters['sessionId']?.trim() ?? '';
    final callback = uri.queryParameters['callback'];
    final callbackUri = callback == null ? null : Uri.tryParse(callback);

    if (habitId == null || habitId <= 0 || title.trim().isEmpty) {
      return null;
    }
    if (minutes == null ||
        minutes < 1 ||
        minutes > 720 ||
        ts == null ||
        sessionId.isEmpty) {
      return null;
    }
    if (callbackUri == null ||
        callbackUri.scheme != schemeSadar ||
        callbackUri.host != 'completed') {
      return null;
    }

    return FocusSessionRequest(
      habitId: habitId,
      title: title,
      targetMinutes: minutes,
      requestedAt: DateTime.fromMillisecondsSinceEpoch(ts),
      sessionId: sessionId,
      callbackUrl: callbackUri.toString(),
    );
  }

  /// Generates URI for returning completed session data from Focus Clock to Sadar
  static Uri buildSadarCompletedUri(FocusSessionResult result) {
    return Uri(
      scheme: schemeSadar,
      host: 'completed',
      queryParameters: {
        'version': version,
        'sessionId': result.sessionId,
        'habitId': result.habitId.toString(),
        'startedAt': result.startedAt.millisecondsSinceEpoch.toString(),
        'endedAt': result.endedAt.millisecondsSinceEpoch.toString(),
        'duration': result.actualDurationMinutes.toString(),
        'status': result.status,
      },
    );
  }

  /// Parses an incoming Sadar completion URI
  static FocusSessionResult? parseSadarCompletedUri(Uri uri) {
    if (uri.scheme != schemeSadar || uri.host != 'completed') return null;
    if (uri.queryParameters['version'] != version) return null;
    final habitId = int.tryParse(uri.queryParameters['habitId'] ?? '');
    final sessionId = uri.queryParameters['sessionId'] ?? '';
    final startTs = int.tryParse(uri.queryParameters['startedAt'] ?? '');
    final endTs = int.tryParse(uri.queryParameters['endedAt'] ?? '');
    final duration = int.tryParse(uri.queryParameters['duration'] ?? '');
    final status = uri.queryParameters['status'];

    if (habitId == null || habitId <= 0 || sessionId.isEmpty) return null;
    if (startTs == null || endTs == null || endTs < startTs) return null;
    if (duration == null || duration < 0 || duration > 720) return null;
    if (status != 'completed' &&
        status != 'cancelled' &&
        status != 'interrupted') {
      return null;
    }

    return FocusSessionResult(
      sessionId: sessionId,
      habitId: habitId,
      startedAt: DateTime.fromMillisecondsSinceEpoch(startTs),
      endedAt: DateTime.fromMillisecondsSinceEpoch(endTs),
      actualDurationMinutes: duration,
      status: status!,
    );
  }

  static bool isAllowedSadarWebCallback(Uri uri) {
    final isLocal =
        (uri.host == 'localhost' || uri.host == '127.0.0.1') &&
        uri.scheme == 'http';
    final isProduction =
        uri.host == 'sadar-web.vercel.app' &&
        uri.scheme == 'https' &&
        uri.port == 443;
    // Each Vercel preview gets a unique hostname. Accept only deployments
    // under this Sadar project and owner scope; reject arbitrary vercel.app
    // hosts so a callback cannot redirect the app to an unrelated origin.
    final isOwnedSadarPreview =
        uri.scheme == 'https' &&
        uri.port == 443 &&
        RegExp(
          r'^sadar-[a-z0-9-]+-zafirs-projects-5b3c6ef2\.vercel\.app$',
        ).hasMatch(uri.host);
    return (isLocal || isProduction || isOwnedSadarPreview) &&
        uri.userInfo.isEmpty &&
        (uri.path.isEmpty || uri.path == '/') &&
        uri.fragment.isEmpty;
  }

  static FocusSessionResult? parseSadarWebCompletedUri(Uri uri) {
    if (!isAllowedSadarWebCallback(uri)) return null;
    final params = uri.queryParameters;
    final isPrefixedCallback = params['fc_version'] == '1';
    final isContractCallback = params['version'] == 'v1';
    if (!isPrefixedCallback && !isContractCallback) return null;

    final habitId = int.tryParse(
      isPrefixedCallback ? params['fc_habit'] ?? '' : params['habitId'] ?? '',
    );
    final sessionId = isPrefixedCallback
        ? params['fc_session'] ?? ''
        : params['sessionId'] ?? '';
    final startedAt = int.tryParse(
      isPrefixedCallback
          ? params['fc_started'] ?? ''
          : params['startedAt'] ?? '',
    );
    final endedAt = int.tryParse(
      isPrefixedCallback ? params['fc_ended'] ?? '' : params['endedAt'] ?? '',
    );
    final durationSeconds = isContractCallback
        ? int.tryParse(params['durationSeconds'] ?? '')
        : null;
    final duration = int.tryParse(
      isPrefixedCallback
          ? params['fc_duration'] ?? ''
          : params['duration'] ?? '',
    );
    final resolvedDuration = durationSeconds == null
        ? duration
        : durationSeconds ~/ 60;
    final status = isPrefixedCallback ? params['fc_status'] : params['status'];

    if (habitId == null || habitId <= 0) {
      return null;
    }
    if (!RegExp(r'^[A-Za-z0-9._:-]{1,128}$').hasMatch(sessionId)) {
      return null;
    }
    if (startedAt == null || endedAt == null || endedAt < startedAt) {
      return null;
    }
    if (resolvedDuration == null ||
        resolvedDuration < 0 ||
        resolvedDuration > 720 ||
        (durationSeconds != null &&
            (durationSeconds < 0 || durationSeconds > 720 * 60))) {
      return null;
    }
    if (status != 'completed' &&
        status != 'cancelled' &&
        status != 'interrupted') {
      return null;
    }

    return FocusSessionResult(
      sessionId: sessionId,
      habitId: habitId,
      startedAt: DateTime.fromMillisecondsSinceEpoch(startedAt),
      endedAt: DateTime.fromMillisecondsSinceEpoch(endedAt),
      actualDurationMinutes: resolvedDuration,
      status: status!,
    );
  }
}
