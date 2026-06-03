import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import 'firebase_options.dart';
import 'src/core/localization/locale_controller.dart';
import 'src/core/logging/app_logger.dart';
import 'src/core/logging/provider_error_observer.dart';
import 'src/core/router/app_router.dart';
import 'src/core/theme/app_theme.dart';
import 'src/shared/services/admin_notifications_listener.dart';
import 'src/shared/services/notifications_service.dart';

Future<void> main() async {
  // Run app inside a zone that catches otherwise-unhandled async errors
  // (uncaught Futures, background callbacks, etc.).
  runZonedGuarded<Future<void>>(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      // Use Android's system Photo Picker (no storage permission needed).
      // This is Google Play's preferred path for apps with an infrequent
      // image-pick need, and lets us drop READ_MEDIA_IMAGES entirely.
      if (Platform.isAndroid) {
        final picker = ImagePickerPlatform.instance;
        if (picker is ImagePickerAndroid) {
          picker.useAndroidPhotoPicker = true;
        }
      }

      // Any crash during Flutter's widget build / layout / paint phases.
      FlutterError.onError = (details) {
        AppLogger.error(
          'flutter.widget',
          error: details.exception,
          stack: details.stack,
          context: {'library': details.library, 'context': details.context?.toString()},
        );
        FlutterError.presentError(details);
      };

      // Anything the engine itself surfaces (platform channel failures, etc.).
      WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
        AppLogger.error('platform.dispatcher', error: error, stack: stack);
        return true;
      };

      try {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
        AppLogger.info('firebase.initialized');
      } catch (e, s) {
        AppLogger.error('firebase.initializeApp', error: e, stack: s);
        rethrow;
      }

      runApp(
        ProviderScope(
          observers: const [ProviderErrorObserver()],
          child: const KrishnaApp(),
        ),
      );
    },
    (error, stack) {
      AppLogger.error('zone.uncaught', error: error, stack: stack);
    },
  );
}

class _NotificationsBootstrap extends ConsumerStatefulWidget {
  const _NotificationsBootstrap({required this.child});
  final Widget child;

  @override
  ConsumerState<_NotificationsBootstrap> createState() =>
      _NotificationsBootstrapState();
}

class _NotificationsBootstrapState
    extends ConsumerState<_NotificationsBootstrap> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(notificationsServiceProvider).init();
    });
  }

  @override
  Widget build(BuildContext context) {
    // Keep the admin-orders listener alive while this scope is mounted.
    // It only actually subscribes when the signed-in user is an admin.
    ref.watch(adminNotificationsBindingProvider);
    return widget.child;
  }
}

class KrishnaApp extends ConsumerWidget {
  const KrishnaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final locale = ref.watch(localeProvider);

    return MaterialApp.router(
      title: 'Krishna Sweets & Snacks',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('fr')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
      builder: (context, child) => _NotificationsBootstrap(
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}
