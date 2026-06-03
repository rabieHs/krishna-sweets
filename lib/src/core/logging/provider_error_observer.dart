import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_logger.dart';

/// Catches every error raised by a Riverpod provider (including async
/// StreamProvider / FutureProvider failures) and funnels it through
/// [AppLogger]. Without this, provider errors only surface via
/// `AsyncValue.error` in widgets and disappear if no widget is watching.
///
/// Firestore "missing index" errors, permission-denied errors, and any other
/// backend failure inside a provider end up here.
class ProviderErrorObserver extends ProviderObserver {
  const ProviderErrorObserver();

  @override
  void providerDidFail(
    ProviderBase<Object?> provider,
    Object error,
    StackTrace stackTrace,
    ProviderContainer container,
  ) {
    AppLogger.error(
      'provider.${provider.name ?? provider.runtimeType}',
      error: error,
      stack: stackTrace,
    );
  }
}
