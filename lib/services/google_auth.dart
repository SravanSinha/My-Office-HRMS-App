import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../config/api_config.dart';

/// "Continue with Google" (batch 61): asks Google for an id_token that the
/// backend checks. No client secret is used anywhere.
///
/// Replace [instance] in tests with a fake.
class GoogleAuth {
  static GoogleAuth instance = GoogleAuth();

  bool _ready = false;

  /// The Google button shows only on Android and iPhone builds.
  bool get available => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Future<void> _init() async {
    if (_ready) return;
    await GoogleSignIn.instance.initialize(
      clientId: Platform.isIOS ? ApiConfig.googleIosClientId : null,
      serverClientId: ApiConfig.googleWebClientId,
    );
    _ready = true;
  }

  /// Opens the Google account picker. Null when the person closed it.
  /// Throws [GoogleAuthFailure] with a message to show otherwise.
  Future<({String idToken, String email})?> signIn() async {
    try {
      await _init();
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null || token.isEmpty) throw const GoogleAuthFailure('Google did not return a sign-in token. Try again.');
      return (idToken: token, email: account.email);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled || e.code == GoogleSignInExceptionCode.interrupted) return null;
      throw GoogleAuthFailure(e.description?.isNotEmpty == true
          ? 'Google sign-in failed: ${e.description}'
          : 'Google sign-in failed. Try again.');
    } on GoogleAuthFailure {
      rethrow;
    } catch (_) {
      throw const GoogleAuthFailure('Google sign-in failed. Try again.');
    }
  }

  /// Forgets the chosen Google account, so the picker shows next time.
  Future<void> signOut() async {
    if (!_ready) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }
}

class GoogleAuthFailure implements Exception {
  const GoogleAuthFailure(this.message);
  final String message;
}
