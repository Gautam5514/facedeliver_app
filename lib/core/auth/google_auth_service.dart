import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../config/firebase_options.dart';
import '../network/api_exception.dart';

/// The Google account someone chose. [idToken] proves it to our API for about
/// an hour; the other two are only for showing on screen.
typedef GoogleAccount = ({String idToken, String name, String email});

/// Proves who the person is with Google. Our API then decides what they may
/// open and issues its own session, so nothing from Firebase is kept.
class GoogleAuthService {
  Future<void>? _ready;

  /// Started on first use: a Firebase problem must never stop the app opening.
  Future<void> _initialize() async {
    await Firebase.initializeApp(options: FirebaseConfig.currentPlatform);
    await GoogleSignIn.instance.initialize(
      clientId: defaultTargetPlatform == TargetPlatform.iOS
          ? FirebaseConfig.iosClientId
          : null,
      serverClientId: FirebaseConfig.webClientId,
    );
  }

  /// The chosen account, or null if the chooser was dismissed.
  Future<GoogleAccount?> requestAccount() async {
    try {
      await (_ready ??= _initialize());
    } catch (error) {
      _ready = null; // Let the next tap try again.
      debugPrint('Google sign-in could not start: $error');
      throw ApiException('Google sign-in is unavailable. Please try again.');
    }

    try {
      final account = await GoogleSignIn.instance.authenticate();
      final credential = await FirebaseAuth.instance.signInWithCredential(
        GoogleAuthProvider.credential(idToken: account.authentication.idToken),
      );
      final user = credential.user;
      final token = await user?.getIdToken();
      final email = user?.email;
      if (user == null || token == null || email == null) {
        throw ApiException('Google sign-in did not work. Please try again.');
      }
      final name = user.displayName?.trim() ?? '';
      return (
        idToken: token,
        name: name.isEmpty ? email.split('@').first : name,
        email: email.toLowerCase(),
      );
    } on GoogleSignInException catch (error) {
      // Android also reports an unregistered signing key as "canceled".
      debugPrint('Google sign-in: ${error.code} ${error.description}');
      if (error.code == GoogleSignInExceptionCode.canceled) return null;
      throw ApiException('Google sign-in did not work. Please try again.');
    } on FirebaseAuthException catch (error) {
      debugPrint('Firebase sign-in: ${error.code} ${error.message}');
      throw ApiException(
        error.code == 'network-request-failed'
            ? 'Could not reach Google. Check your connection and try again.'
            : 'Google sign-in did not work. Please try again.',
      );
    } finally {
      await _forget();
    }
  }

  /// So the account chooser appears again next time, on a shared phone too.
  Future<void> _forget() async {
    try {
      await FirebaseAuth.instance.signOut();
      await GoogleSignIn.instance.signOut();
    } catch (error) {
      debugPrint('Google sign-out: $error');
    }
  }
}
