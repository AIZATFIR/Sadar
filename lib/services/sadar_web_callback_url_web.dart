import 'package:web/web.dart' as web;

void navigateToFocusClock(Uri uri) {
  web.window.location.href = uri.toString();
}

void clearSadarWebCallbackQuery() {
  final current = Uri.parse(web.window.location.href);
  final params = {...current.queryParameters}
    ..removeWhere(
      (key, _) =>
          key.startsWith('fc_') ||
          const {
            'version',
            'sessionId',
            'habitId',
            'startedAt',
            'endedAt',
            'duration',
            'durationSeconds',
            'status',
          }.contains(key),
    );
  final next = current.replace(queryParameters: params);
  web.window.history.replaceState(
    null,
    '',
    '${next.path}${next.hasQuery ? '?${next.query}' : ''}${next.hasFragment ? '#${next.fragment}' : ''}',
  );
}
