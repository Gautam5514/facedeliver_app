import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Firebase project `qrscan-b8a44`. These values identify the project and are
/// public by design; they ship inside every copy of the app.
class FirebaseConfig {
  const FirebaseConfig._();

  /// The audience Google issues Android and iOS ID tokens for.
  static const String webClientId =
      '163466647301-6h6k9ce0ah4d64g4l47jc8vdd1oba9nh.apps.googleusercontent.com';

  /// Its reverse is the URL scheme in ios/Runner/Info.plist.
  static const String iosClientId =
      '163466647301-cknmf1hh1bckqk7n4d1p0rquft4be46l.apps.googleusercontent.com';

  static FirebaseOptions get currentPlatform =>
      switch (defaultTargetPlatform) {
        TargetPlatform.android => _android,
        TargetPlatform.iOS => _ios,
        _ => throw UnsupportedError('Google sign-in needs Android or iOS.'),
      };

  static const _android = FirebaseOptions(
    apiKey: 'AIzaSyBqFMn0Sqdh0-XbtswbNuuen8mi-patxrE',
    appId: '1:163466647301:android:1ea752c68c4c0a577b096c',
    messagingSenderId: '163466647301',
    projectId: 'qrscan-b8a44',
    storageBucket: 'qrscan-b8a44.firebasestorage.app',
  );

  static const _ios = FirebaseOptions(
    apiKey: 'AIzaSyDRbcgRb5UDQEpcaI6Z8jmsBtc9pEVXB3A',
    appId: '1:163466647301:ios:a60f52f67a79b6c47b096c',
    messagingSenderId: '163466647301',
    projectId: 'qrscan-b8a44',
    storageBucket: 'qrscan-b8a44.firebasestorage.app',
    iosBundleId: 'in.facedeliver.app',
    iosClientId: iosClientId,
  );
}
