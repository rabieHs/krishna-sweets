import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/logging/app_logger.dart';
import '../models/app_user.dart';

class AuthService {
  AuthService(this._auth, this._db);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  Stream<User?> authStateChanges() => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Future<AppUser?> currentAppUser() async {
    final u = _auth.currentUser;
    if (u == null) return null;
    final snap = await _db.collection('users').doc(u.uid).get();
    if (!snap.exists) return null;
    return AppUser.fromMap(u.uid, snap.data()!);
  }

  Future<AppUser> signInWithEmail(String email, String password) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    return _ensureUserDoc(cred.user!);
  }

  Future<AppUser> registerWithEmail(
    String email,
    String password, {
    String? name,
    String? phone,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    if (name != null) await cred.user!.updateDisplayName(name);
    return _ensureUserDoc(cred.user!, name: name, phone: phone);
  }

  Future<AppUser> signInWithGoogle() async {
    final google = GoogleSignIn();
    final acc = await google.signIn();
    if (acc == null) {
      throw FirebaseAuthException(code: 'cancelled');
    }
    final auth = await acc.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: auth.accessToken,
      idToken: auth.idToken,
    );
    final cred = await _auth.signInWithCredential(credential);
    return _ensureUserDoc(cred.user!, name: cred.user!.displayName);
  }

  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  /// Reauthenticates the current Email/Password user with their password
  /// before a sensitive operation (delete account, change email, etc.).
  /// Firebase rejects those operations if the last sign-in was more than
  /// a few minutes ago. Throws on bad password.
  Future<void> reauthenticateWithPassword(String password) async {
    final u = _auth.currentUser;
    if (u == null || u.email == null) {
      throw FirebaseAuthException(
        code: 'no-user',
        message: 'You are not signed in.',
      );
    }
    final cred = EmailAuthProvider.credential(
      email: u.email!,
      password: password,
    );
    await u.reauthenticateWithCredential(cred);
  }

  /// Same as above but for Google-signed-in users — triggers a fresh
  /// Google sign-in and uses the resulting credential to reauthenticate.
  Future<void> reauthenticateWithGoogle() async {
    final u = _auth.currentUser;
    if (u == null) {
      throw FirebaseAuthException(
        code: 'no-user',
        message: 'You are not signed in.',
      );
    }
    final google = GoogleSignIn();
    final acc = await google.signIn();
    if (acc == null) {
      throw FirebaseAuthException(
        code: 'cancelled',
        message: 'Google sign-in was cancelled.',
      );
    }
    final auth = await acc.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: auth.accessToken,
      idToken: auth.idToken,
    );
    await u.reauthenticateWithCredential(credential);
  }

  /// True when the current user signed in via Google. Used by the UI to
  /// pick the right reauthentication prompt.
  bool get currentUserUsedGoogle {
    final u = _auth.currentUser;
    if (u == null) return false;
    return u.providerData.any((p) => p.providerId == 'google.com');
  }

  /// Soft-deletes the signed-in user:
  ///   1. Past orders are anonymized — name, phone, WhatsApp blanked out,
  ///      `userId` replaced by a tombstone. Line items & totals stay so
  ///      the shop's accounting is intact (legally required in France).
  ///   2. Saved addresses are deleted.
  ///   3. Wishlist is cleared.
  ///   4. The user doc is marked `deleted: true` and PII fields are wiped.
  ///   5. The Firebase Auth account is deleted so the user can't sign in
  ///      again with the same credentials.
  ///
  /// Must be called *after* a successful reauthentication.
  Future<void> deleteAccount() async {
    final u = _auth.currentUser;
    if (u == null) {
      throw FirebaseAuthException(
        code: 'no-user',
        message: 'You are not signed in.',
      );
    }
    final uid = u.uid;

    // 1. Anonymize orders.
    final orders = await _db
        .collection('orders')
        .where('userId', isEqualTo: uid)
        .get();
    final batch = _db.batch();
    for (final doc in orders.docs) {
      batch.update(doc.reference, {
        'userId': 'deleted',
        'whatsappPhone': '',
        'address.fullName': 'Deleted user',
        'address.phone': '',
      });
    }

    // 2. Delete addresses subcollection.
    final addresses =
        await _db.collection('users').doc(uid).collection('addresses').get();
    for (final a in addresses.docs) {
      batch.delete(a.reference);
    }

    // 3. Clear wishlist (stored on user doc as a list field).
    // 4. Mark user as deleted with PII wiped.
    batch.set(
      _db.collection('users').doc(uid),
      {
        'deleted': true,
        'deletedAt': FieldValue.serverTimestamp(),
        'name': null,
        'phone': null,
        'email': '',
        'fcmToken': FieldValue.delete(),
        'wishlist': [],
      },
      SetOptions(merge: true),
    );

    await batch.commit();

    // 5. Sign out from Google (best effort) and delete the Auth user.
    try {
      await GoogleSignIn().signOut();
    } catch (e, s) {
      AppLogger.error('auth.googleSignOutOnDelete', error: e, stack: s);
    }
    await u.delete();
  }

  Future<void> signOut() async {
    try {
      await GoogleSignIn().signOut();
    } catch (e, s) {
      // Google sign-out is best-effort; Firebase sign-out still runs below.
      AppLogger.error('auth.googleSignOut', error: e, stack: s);
    }
    await _auth.signOut();
  }

  Future<AppUser> _ensureUserDoc(
    User u, {
    String? name,
    String? phone,
  }) async {
    final ref = _db.collection('users').doc(u.uid);
    final snap = await ref.get();
    if (snap.exists) {
      return AppUser.fromMap(u.uid, snap.data()!);
    }
    final user = AppUser(
      uid: u.uid,
      email: u.email ?? '',
      name: name ?? u.displayName,
      phone: phone ?? u.phoneNumber,
      role: UserRole.customer,
      createdAt: DateTime.now(),
    );
    await ref.set(user.toMap());
    return user;
  }
}

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(FirebaseAuth.instance, FirebaseFirestore.instance);
});

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authServiceProvider).authStateChanges();
});

/// Live-tracks the signed-in user's Firestore doc. Re-subscribes automatically
/// when the Firebase auth state changes (login, logout, account switch), so
/// the UI never shows stale "guest" state after sign-in.
final appUserProvider = StreamProvider<AppUser?>((ref) {
  final authState = ref.watch(authStateProvider);
  final firebaseUser = authState.value;
  if (firebaseUser == null) {
    return Stream.value(null);
  }
  return FirebaseFirestore.instance
      .collection('users')
      .doc(firebaseUser.uid)
      .snapshots()
      .map((snap) {
    if (!snap.exists) return null;
    return AppUser.fromMap(firebaseUser.uid, snap.data()!);
  });
});
