// File được khởi tạo cho FITAPP.
// Bạn có thể chạy lệnh `flutterfire configure` để tự động cập nhật các khoá cấu hình Firebase chính xác từ Console.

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
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for windows.',
        );
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAx7yONOc_aUWoU0fdVyianLjoEzMxPILA',
    appId: '1:56014625491:web:064eb02ca531b003f99226',
    messagingSenderId: '56014625491',
    projectId: 'olympicday',
    authDomain: 'olympicday.firebaseapp.com',
    storageBucket: 'olympicday.firebasestorage.app',
    measurementId: 'G-X51L98FT7G',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBh_TFf6yPpzD1-tML8lXxfss9-Ecwg_9g',
    appId: '1:56014625491:android:6d475cfc800d74edf99226',
    messagingSenderId: '56014625491',
    projectId: 'olympicday',
    storageBucket: 'olympicday.firebasestorage.app',
  );
  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyAx7yONOc_aUWoU0fdVyianLjoEzMxPILA',
    appId: '1:56014625491:ios:fitapp-ios',
    messagingSenderId: '56014625491',
    projectId: 'olympicday',
    storageBucket: 'olympicday.firebasestorage.app',
    iosBundleId: 'com.fitapp.fitapp',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyAx7yONOc_aUWoU0fdVyianLjoEzMxPILA',
    appId: '1:56014625491:ios:fitapp-ios',
    messagingSenderId: '56014625491',
    projectId: 'olympicday',
    storageBucket: 'olympicday.firebasestorage.app',
    iosBundleId: 'com.fitapp.fitapp',
  );
}
