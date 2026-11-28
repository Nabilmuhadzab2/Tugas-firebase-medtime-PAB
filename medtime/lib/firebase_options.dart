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
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCCN4hFw3b4Invbp-8G61yJhHdvdIxn_eU',
    appId: '1:295834976896:web:ae3b4b473d0fef6b839c65',
    messagingSenderId: '295834976896',
    projectId: 'medtime-ebbf2',
    authDomain: 'medtime-ebbf2.firebaseapp.com',
    storageBucket: 'medtime-ebbf2.firebasestorage.app',
    measurementId: 'G-5PDSRKG6PT',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCyco9I2BVdZ1I7uYieo0QTOrcehWJLbB4',
    appId: '1:295834976896:android:353cc2486470a8e0839c65',
    messagingSenderId: '295834976896',
    projectId: 'medtime-ebbf2',
    storageBucket: 'medtime-ebbf2.firebasestorage.app',
  );
  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyCpcQPrUtahypOyyRQ0TVbSP1uTisT_TPA',
    appId: '1:1078802544816:web:01c8867bd08d723c76e375',
    messagingSenderId: '1078802544816',
    projectId: 'medtime-app-8b8a4',
    storageBucket: 'medtime-app-8b8a4.firebasestorage.app',
    iosBundleId: 'com.example.medtime',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyCpcQPrUtahypOyyRQ0TVbSP1uTisT_TPA',
    appId: '1:1078802544816:web:01c8867bd08d723c76e375',
    messagingSenderId: '1078802544816',
    projectId: 'medtime-app-8b8a4',
    storageBucket: 'medtime-app-8b8a4.firebasestorage.app',
    iosBundleId: 'com.example.medtime',
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyCpcQPrUtahypOyyRQ0TVbSP1uTisT_TPA',
    appId: '1:1078802544816:web:01c8867bd08d723c76e375',
    messagingSenderId: '1078802544816',
    projectId: 'medtime-app-8b8a4',
    authDomain: 'medtime-app-8b8a4.firebaseapp.com',
    storageBucket: 'medtime-app-8b8a4.firebasestorage.app',
    measurementId: 'G-MPQJH7BZMG',
  );
}
