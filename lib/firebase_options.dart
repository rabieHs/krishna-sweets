// Placeholder — replace by running:
//   dart pub global activate flutterfire_cli
//   flutterfire configure --project=<your-firebase-project-id>
//
// That command regenerates this file with real API keys for each platform.
// Until then, Firebase.initializeApp() in main.dart is wrapped in try/catch
// so the UI still boots for design iteration.

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError('Platform not configured');
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBqnBLn1KAlMsIuRP-Qz65ymPpZ7wceMvw',
    appId: '1:925306990538:android:085a2e3ec989a831f52933',
    messagingSenderId: '925306990538',
    projectId: 'fottsphare',
    storageBucket: 'fottsphare.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyANZCX_MfbSLPGPOfYSJZixB-mpNXMgzxo',
    appId: '1:925306990538:ios:9f1455c9d7ca4ea6f52933',
    messagingSenderId: '925306990538',
    projectId: 'fottsphare',
    storageBucket: 'fottsphare.firebasestorage.app',
    iosBundleId: 'com.krishnasweetsparis.krishnaSweets',
  );

}