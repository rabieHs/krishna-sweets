import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/logging/app_logger.dart';
import 'firestore_paths.dart';

/// Handles all FCM plumbing:
///  - requesting OS permission
///  - getting / refreshing the device's FCM token
///  - persisting it on the signed-in user's Firestore doc
///  - subscribing admins to the `admins` topic so server-side pushes can fan
///    out to every admin device with one HTTP call
///  - displaying foreground messages as local notifications
class NotificationsService {
  NotificationsService(this._messaging, this._auth, this._db);
  final FirebaseMessaging _messaging;
  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  static const _channelId = 'krishna_orders';
  static const _channelName = 'Order updates';
  static const _channelDescription =
      'Notifications about new orders, status updates, and offers';

  bool _initialized = false;

  /// Call once after Firebase has been initialised (e.g. on app start).
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      await _messaging.requestPermission(alert: true, badge: true, sound: true);

      // Local notifications setup (so we can display foreground pushes).
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const iosInit = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      await _local.initialize(
        const InitializationSettings(android: androidInit, iOS: iosInit),
      );

      // Android needs a notification channel created up front.
      if (Platform.isAndroid) {
        await _local
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.createNotificationChannel(
              const AndroidNotificationChannel(
                _channelId,
                _channelName,
                description: _channelDescription,
                importance: Importance.high,
              ),
            );
      }

      // Bind any existing token now (the user may already be logged in).
      await _bindToken();
      _messaging.onTokenRefresh.listen(_saveToken);

      // Foreground push → local notification + log.
      FirebaseMessaging.onMessage.listen(_onForegroundMessage);
    } catch (e, s) {
      AppLogger.error('notifications.init', error: e, stack: s);
    }
  }

  /// Re-saves the FCM token on the freshly-signed-in user's Firestore doc.
  /// Call from auth_service after a successful login or registration.
  Future<void> bindCurrentUser({bool isAdmin = false}) async {
    try {
      await _bindToken();
      if (isAdmin) {
        await subscribeAdminTopic();
      }
    } catch (e, s) {
      AppLogger.error('notifications.bindCurrentUser',
          error: e, stack: s, context: {'isAdmin': isAdmin});
    }
  }

  /// Clears the stored FCM token from the previous user's doc and unsubscribes
  /// from the admins topic. Call before signing out.
  Future<void> clearForCurrentUser({bool wasAdmin = false}) async {
    try {
      final uid = _auth.currentUser?.uid;
      if (uid != null) {
        await _db.doc(FirestorePaths.user(uid)).set(
          {'fcmToken': FieldValue.delete()},
          SetOptions(merge: true),
        );
      }
      if (wasAdmin) {
        await _messaging.unsubscribeFromTopic('admins');
      }
    } catch (e, s) {
      AppLogger.error('notifications.clearForCurrentUser',
          error: e, stack: s);
    }
  }

  /// Subscribe an admin device to the `admins` topic. A server (or Cloud
  /// Function) can then push to that topic and reach every admin in one call.
  Future<void> subscribeAdminTopic() async {
    try {
      await _messaging.subscribeToTopic('admins');
      AppLogger.info('notifications.subscribed', data: {'topic': 'admins'});
    } catch (e, s) {
      AppLogger.error('notifications.subscribeAdminTopic',
          error: e, stack: s);
    }
  }

  Future<void> _bindToken() async {
    final token = await _messaging.getToken();
    if (token != null) await _saveToken(token);
  }

  Future<void> _saveToken(String token) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    await _db.doc(FirestorePaths.user(uid)).set(
      {
        'fcmToken': token,
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
        'platform': Platform.isIOS ? 'ios' : 'android',
      },
      SetOptions(merge: true),
    );
    AppLogger.info('notifications.tokenSaved', data: {'uid': uid});
  }

  Future<void> _onForegroundMessage(RemoteMessage m) async {
    AppLogger.info(
      'push.foreground',
      data: {
        'title': m.notification?.title,
        'body': m.notification?.body,
        'data': m.data,
      },
    );
    final n = m.notification;
    if (n == null) return;
    await _local.show(
      m.hashCode,
      n.title,
      n.body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }

  /// Show a manual local notification. Used by the admin in-app listener so
  /// the owner is alerted to a new order even without Cloud Functions wired
  /// up.
  Future<void> showLocal({
    required String title,
    required String body,
    String? payload,
  }) async {
    await _local.show(
      DateTime.now().millisecondsSinceEpoch.remainder(1 << 31),
      title,
      body,
      NotificationDetails(
        android: const AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      payload: payload,
    );
  }
}

final notificationsServiceProvider = Provider<NotificationsService>((ref) {
  return NotificationsService(
    FirebaseMessaging.instance,
    FirebaseAuth.instance,
    FirebaseFirestore.instance,
  );
});
