import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for IN & OUT Budget Manager
/// Same project as web: in-out-budget-manager
class DefaultFirebaseOptions {
  static const String webGoogleClientId =
      '261710938232-2nqq5ihfeqesmrv91tvqcsnnkdiv3i73.apps.googleusercontent.com';

  static const String _iosApiKey = String.fromEnvironment(
    'IOS_FIREBASE_API_KEY',
    defaultValue: 'AIzaSyAbBPE0dwJTexf_Lktv6xLFTlBFU5v8Ei4',
  );
  static const String _iosAppId = String.fromEnvironment(
    'IOS_FIREBASE_APP_ID',
    defaultValue: '1:261710938232:ios:4e1842cb54b387e821ad8d',
  );
  static const String _iosMessagingSenderId = String.fromEnvironment(
    'IOS_MESSAGING_SENDER_ID',
    defaultValue: '261710938232',
  );
  static const String _iosProjectId = String.fromEnvironment(
    'IOS_PROJECT_ID',
    defaultValue: 'in-out-budget-manager',
  );
  static const String _iosStorageBucket = String.fromEnvironment(
    'IOS_STORAGE_BUCKET',
    defaultValue: 'in-out-budget-manager.firebasestorage.app',
  );
  static const String _iosClientId = String.fromEnvironment(
    'IOS_GOOGLE_CLIENT_ID',
    defaultValue:
        '261710938232-rqjmptee9g6l17noqpd05jsusm6c44ie.apps.googleusercontent.com',
  );
  static const String _iosBundleId = String.fromEnvironment(
    'IOS_BUNDLE_ID',
    defaultValue: 'com.inout.budgetmanager.mobileApp',
  );

  static String? get iosGoogleClientId =>
      _iosClientId.isEmpty ? null : _iosClientId;

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.windows:
        return windows;
      default:
        return web;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBvoQmmzWwjGqfhIVKBiE8ridGEOdjAnoo',
    appId: '1:261710938232:web:256cfd1a4588756e21ad8d',
    messagingSenderId: '261710938232',
    projectId: 'in-out-budget-manager',
    authDomain: 'in-out-budget-manager.firebaseapp.com',
    storageBucket: 'in-out-budget-manager.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBvoQmmzWwjGqfhIVKBiE8ridGEOdjAnoo',
    appId: '1:261710938232:android:256cfd1a4588756e21ad8d',
    messagingSenderId: '261710938232',
    projectId: 'in-out-budget-manager',
    storageBucket: 'in-out-budget-manager.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: _iosApiKey,
    appId: _iosAppId,
    messagingSenderId: _iosMessagingSenderId,
    projectId: _iosProjectId,
    storageBucket: _iosStorageBucket,
    iosClientId: _iosClientId == '' ? null : _iosClientId,
    iosBundleId: _iosBundleId == '' ? null : _iosBundleId,
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyBvoQmmzWwjGqfhIVKBiE8ridGEOdjAnoo',
    appId: '1:261710938232:web:256cfd1a4588756e21ad8d',
    messagingSenderId: '261710938232',
    projectId: 'in-out-budget-manager',
    storageBucket: 'in-out-budget-manager.firebasestorage.app',
  );
}
