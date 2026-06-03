import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Central place for reporting caught errors. Every try/catch in the app
/// funnels through [AppLogger.error] so failures never disappear silently.
///
/// Firebase exceptions are detected and formatted with their platform-specific
/// fields (code, plugin, message) so debugging is easier than reading a bare
/// `Exception: ...` string. Firestore errors surface as [FirebaseException]
/// with `plugin == "cloud_firestore"`, so the generic FirebaseException branch
/// handles them.
class AppLogger {
  AppLogger._();

  /// Report an error caught in a try/catch. Pass [where] to tag the call site
  /// (e.g. `"auth.signIn"`), [error] as the caught exception, and optionally
  /// [stack] (the matching `StackTrace`).
  static void error(
    String where, {
    required Object error,
    StackTrace? stack,
    Map<String, Object?>? context,
  }) {
    final buffer = StringBuffer()
      ..writeln('═══ APP ERROR @ $where ═══')
      ..writeln(_format(error));
    if (context != null && context.isNotEmpty) {
      buffer.writeln('context: $context');
    }
    if (stack != null) {
      buffer.writeln('stack:\n$stack');
    }
    buffer.writeln('═══════════════════════════');

    // debugPrint chunks long strings so iOS logcat doesn't truncate.
    debugPrint(buffer.toString());
  }

  /// Informational log — for tracing non-error events (FCM ready, cart saved,
  /// etc). No-op in release builds.
  static void info(String message, {Map<String, Object?>? data}) {
    if (!kDebugMode) return;
    if (data == null || data.isEmpty) {
      debugPrint('[info] $message');
    } else {
      debugPrint('[info] $message $data');
    }
  }

  static String _format(Object error) {
    if (error is FirebaseAuthException) {
      return '[FirebaseAuth] code="${error.code}"\n'
          'message: ${error.message ?? "(none)"}\n'
          'plugin: ${error.plugin}';
    }
    if (error is FirebaseException) {
      return '[FirebaseException] plugin="${error.plugin}" '
          'code="${error.code}"\n'
          'message: ${error.message ?? "(none)"}';
    }
    return '[${error.runtimeType}] $error';
  }
}
