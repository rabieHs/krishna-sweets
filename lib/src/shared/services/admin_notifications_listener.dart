import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/logging/app_logger.dart';
import 'auth_service.dart';
import 'firestore_paths.dart';
import 'notifications_service.dart';

/// Watches the `admin_notifications` collection while the signed-in user is an
/// admin and surfaces each new entry as a local notification. This is the
/// client-only fallback when a Cloud Function (which would actually fan out
/// FCM messages to admin tokens / the admins topic) hasn't been deployed yet.
///
/// Because every admin app instance runs this same listener, only the admin
/// devices that are currently online will see the alert. The Cloud Function
/// route is documented in `functions/index.js` (added below) for full
/// background-push delivery.
class AdminNotificationsListener {
  AdminNotificationsListener(this._db, this._notifications);
  final FirebaseFirestore _db;
  final NotificationsService _notifications;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;
  // Track docs we've already shown so a re-subscription doesn't replay them.
  final Set<String> _shown = {};
  // Initial snapshot is silenced — only show notifications for orders that
  // arrive *after* the listener starts, not historical ones.
  bool _primed = false;

  void start() {
    if (_sub != null) return;
    _primed = false;
    _shown.clear();
    _sub = _db
        .collection(FirestorePaths.adminNotifications())
        .where('type', isEqualTo: 'new_order')
        .orderBy('createdAt', descending: true)
        .limit(20)
        .snapshots()
        .listen(_onSnapshot, onError: (Object e, StackTrace s) {
      AppLogger.error('adminNotifications.listen', error: e, stack: s);
    });
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
    _primed = false;
    _shown.clear();
  }

  Future<void> _onSnapshot(
    QuerySnapshot<Map<String, dynamic>> snap,
  ) async {
    if (!_primed) {
      // First snapshot: just remember every existing doc id without alerting.
      for (final d in snap.docs) {
        _shown.add(d.id);
      }
      _primed = true;
      return;
    }

    for (final change in snap.docChanges) {
      if (change.type != DocumentChangeType.added) continue;
      final id = change.doc.id;
      if (_shown.contains(id)) continue;
      _shown.add(id);

      final data = change.doc.data() ?? {};
      final orderId = data['orderId'] as String? ?? '';
      final customer = data['customerName'] as String? ?? 'A customer';
      final total = (data['total'] as num?)?.toDouble() ?? 0;
      final count = (data['itemCount'] as num?)?.toInt() ?? 0;

      await _notifications.showLocal(
        title: 'New order received',
        body:
            '$customer · $count item${count == 1 ? '' : 's'} · € ${total.toStringAsFixed(2)}',
        payload: orderId.isEmpty ? null : '/order/$orderId',
      );
    }
  }
}

final adminNotificationsListenerProvider =
    Provider<AdminNotificationsListener>((ref) {
  return AdminNotificationsListener(
    FirebaseFirestore.instance,
    ref.read(notificationsServiceProvider),
  );
});

/// Auto-starts/stops the admin notifications listener as the signed-in user's
/// admin status changes. Read in a top-level widget to keep it alive.
final adminNotificationsBindingProvider = Provider<void>((ref) {
  final asyncUser = ref.watch(appUserProvider);
  final listener = ref.read(adminNotificationsListenerProvider);
  asyncUser.whenData((u) {
    if (u != null && u.isAdmin) {
      listener.start();
    } else {
      listener.stop();
    }
  });
  ref.onDispose(listener.stop);
});
