import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
      case TargetPlatform.linux:
        return android;
      case TargetPlatform.fuchsia:
        throw UnsupportedError('Firebase is not configured for Fuchsia.');
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDs_xm7aZpvaRAlq4sR9f2nnGJGJ4r5PX0',
    appId: '1:617046581051:android:79ef4e10cb698d11f4a11e',
    messagingSenderId: '617046581051',
    projectId: 'batodristi',
    databaseURL: 'https://batodristi-default-rtdb.firebaseio.com',
    storageBucket: 'batodristi.firebasestorage.app',
  );
}
