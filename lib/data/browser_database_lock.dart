import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// Holds one browser database open only in a single tab.
///
/// Drift's unsafe IndexedDB mode is durable, but it cannot coordinate writes
/// from two tabs. The Web Locks API makes that fallback single-writer.
class BrowserDatabaseLock {
  BrowserDatabaseLock._(this._release, this._request);

  final Completer<void> _release;
  final Future<void> _request;

  static Future<BrowserDatabaseLock> acquire(String name) async {
    final navigator = web.window.navigator;
    if (!(navigator as JSObject).has('locks')) {
      throw UnsupportedError(
        'Browser storage needs Web Locks to prevent cross-tab data loss.',
      );
    }

    final acquired = Completer<void>.sync();
    final release = Completer<void>();
    final JSFunction callback = (JSAny? lock) {
      if (lock == null) {
        acquired.completeError(const BrowserDatabaseAlreadyOpenException());
        return Future<void>.value().toJS;
      }
      acquired.complete();
      return release.future.toJS;
    }.toJS;
    final request = navigator.locks
        .request(
          name,
          web.LockOptions(mode: 'exclusive', ifAvailable: true),
          callback,
        )
        .toDart
        .then<void>((_) {});
    final observedRequest = request.onError((Object error, StackTrace stack) {
      if (!acquired.isCompleted) acquired.completeError(error, stack);
    });

    await acquired.future;
    return BrowserDatabaseLock._(release, observedRequest);
  }

  Future<void> close() async {
    if (!_release.isCompleted) _release.complete();
    await _request;
  }
}

class BrowserDatabaseAlreadyOpenException implements Exception {
  const BrowserDatabaseAlreadyOpenException();

  @override
  String toString() => 'Database is already open in another tab.';
}
