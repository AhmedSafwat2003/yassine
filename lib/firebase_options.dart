import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;

      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  // Web
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAdT-mRkShy7SmBZVKOVO8FnOXJKv0BfLE',
    appId: '1:555065321388:web:e4509d4be1f56e158e3c09',
    messagingSenderId: '555065321388',
    projectId: 'smartwatch-health-demo',
    authDomain: 'smartwatch-health-demo.firebaseapp.com',
    storageBucket: 'smartwatch-health-demo.firebasestorage.app',
    measurementId: 'G-G1ZL7PBFWY',
    databaseURL:
        'https://smartwatch-health-demo-default-rtdb.europe-west1.firebasedatabase.app',
  );

  // Android
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDYQv_bybrmY6E7HWFtPK81zUunT68dDX4',
    appId: '1:555065321388:android:389d841d1c1618198e3c09',
    messagingSenderId: '555065321388',
    projectId: 'smartwatch-health-demo',
    storageBucket: 'smartwatch-health-demo.firebasestorage.app',
    databaseURL:
        'https://smartwatch-health-demo-default-rtdb.europe-west1.firebasedatabase.app',
  );
}