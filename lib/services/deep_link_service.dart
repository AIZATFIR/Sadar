import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import 'focus_session_contract.dart';
import 'sadar_web_callback_url_stub.dart'
    if (dart.library.js_interop) 'sadar_web_callback_url_web.dart'
    as web_navigation;

const _focusClockWebBaseUrl = String.fromEnvironment(
  'FOCUS_CLOCK_WEB_BASE_URL',
  defaultValue: 'https://focus-clock-web.vercel.app',
);
const _sadarWebBaseUrl = String.fromEnvironment(
  'SADAR_WEB_BASE_URL',
  defaultValue: 'https://sadar-web.vercel.app',
);

class TimerLaunchParams {
  final int habitId;
  final String title;
  final int durationMinutes;
  final String? iconKey;
  final int? colorValue;
  final String? callbackUrl;

  const TimerLaunchParams({
    required this.habitId,
    required this.title,
    required this.durationMinutes,
    this.iconKey,
    this.colorValue,
    this.callbackUrl,
  });

  Uri toUri() {
    final uri = FocusSessionContract.buildFocusClockUri(
      FocusSessionRequest(
        habitId: habitId,
        title: title,
        targetMinutes: durationMinutes,
        requestedAt: DateTime.now(),
        callbackUrl: callbackUrl,
      ),
    );
    final params = Map<String, String>.from(uri.queryParameters);
    if (iconKey != null) params['icon'] = iconKey!;
    if (colorValue != null) params['color'] = colorValue!.toString();
    return uri.replace(queryParameters: params);
  }

  static TimerLaunchParams? fromUri(Uri uri) {
    final request = FocusSessionContract.parseFocusClockUri(uri);
    if (request == null) return null;
    final params = uri.queryParameters;
    return TimerLaunchParams(
      habitId: request.habitId,
      title: request.title,
      durationMinutes: request.targetMinutes,
      iconKey: params['icon'],
      colorValue: int.tryParse(params['color'] ?? ''),
      callbackUrl: params['callback'],
    );
  }
}

class DeepLinkService {
  static Uri get sadarWebCallbackUri => Uri.parse(
    _sadarWebBaseUrl,
  ).replace(path: '/', query: null, fragment: null);

  static Uri buildFocusClockWebTimerUri({
    required int habitId,
    required String title,
    required int durationMinutes,
    required Uri callbackUri,
  }) {
    final now = DateTime.now();
    final baseUri = Uri.parse(_focusClockWebBaseUrl);
    return baseUri.replace(
      path: '/',
      queryParameters: {
        'task': title,
        'duration': durationMinutes.toString(),
        'autoStart': 'true',
        'habitId': habitId.toString(),
        'sessionId': const Uuid().v4(),
        'timestamp': now.millisecondsSinceEpoch.toString(),
        'callback': callbackUri.toString(),
      },
    );
  }

  static Future<bool> launchFocusClockWebTimer({
    required int habitId,
    required String title,
    required int durationMinutes,
    Uri? callbackUri,
  }) async {
    if (durationMinutes < 1 || durationMinutes > 720) return false;
    final uri = buildFocusClockWebTimerUri(
      habitId: habitId,
      title: title,
      durationMinutes: durationMinutes,
      callbackUri: callbackUri ?? Uri.base.resolve('/'),
    );
    if (kIsWeb) {
      web_navigation.navigateToFocusClock(uri);
      return true;
    }
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (error) {
      debugPrint('DeepLinkService.launchFocusClockWebTimer error: $error');
      return false;
    }
  }

  /// Attempts to launch Focus Clock native timer via URL scheme.
  /// Returns true if successfully launched, false if not supported or app not installed.
  static Future<bool> launchFocusClockTimer(TimerLaunchParams params) async {
    final uri = params.toUri();
    try {
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('DeepLinkService.launchFocusClockTimer error: $e');
    }
    return false;
  }

  /// Sends completion callback back to Sadar.
  static Future<bool> notifySadarCompleted({
    required String callbackUrl,
    required int habitId,
    required int completedMinutes,
  }) async {
    try {
      final baseUri = Uri.parse(callbackUrl);
      final uri = baseUri.replace(
        queryParameters: {
          ...baseUri.queryParameters,
          'habitId': habitId.toString(),
          'duration': completedMinutes.toString(),
          'status': 'completed',
        },
      );
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('DeepLinkService.notifySadarCompleted error: $e');
    }
    return false;
  }
}
