import 'package:dio/dio.dart';

import '../../core/network/api_client.dart';
import '../models/app_user.dart';

typedef AuthResult = ({String token, AppUser user});

AuthResult parseAuthResult(Map<String, dynamic> json) => (
  token: (json['token'] as String? ?? '').trim(),
  user: AppUser.fromJson((json['user'] as Map<String, dynamic>?) ?? const {}),
);

class AuthRepository {
  AuthRepository(this._api);

  final ApiClient _api;

  AuthResult _parse(Map<String, dynamic> json) => parseAuthResult(json);

  /// Guests never set a password; they prove the email is theirs with a
  /// six-digit code sent to it. Returns the server's message to show.
  Future<String> requestGuestCode(String email) async {
    final json = await _api.post(
      '/auth/guest-login/code',
      body: {'email': email.trim().toLowerCase()},
    );
    return json['message'] as String? ?? 'We have emailed you a 6-digit code.';
  }

  Future<AuthResult> guestLogin({
    required String email,
    required String code,
  }) async {
    final json = await _api.post(
      '/auth/guest-login',
      body: {'email': email.trim().toLowerCase(), 'code': code.trim()},
    );
    return _parse(json);
  }

  Future<AuthResult> adminLogin({
    required String email,
    required String password,
  }) async {
    final json = await _api.post(
      '/auth/login',
      body: {'email': email.trim().toLowerCase(), 'password': password},
    );
    return _parse(json);
  }

  /// Returns the server's message to show, the same whether or not the account
  /// exists.
  Future<String> requestPasswordReset(String email) async {
    final json = await _api.post(
      '/auth/forgot-password',
      body: {'email': email.trim().toLowerCase()},
    );
    return json['message'] as String? ?? 'We have emailed you a 6-digit code.';
  }

  Future<AuthResult> resetPassword({
    required String email,
    required String code,
    required String password,
  }) async {
    final json = await _api.post(
      '/auth/reset-password',
      body: {
        'email': email.trim().toLowerCase(),
        'code': code.trim(),
        'password': password,
      },
    );
    return _parse(json);
  }

  Future<AuthResult> changePassword({
    required String current,
    required String next,
  }) async {
    final json = await _api.put(
      '/auth/me/password',
      body: {'currentPassword': current, 'newPassword': next},
    );
    return _parse(json);
  }

  /// Anyone may host events once they prove the email is theirs. Returns the
  /// server's message to show.
  Future<String> requestSignupCode(String email) async {
    final json = await _api.post(
      '/auth/signup/code',
      body: {'email': email.trim().toLowerCase()},
    );
    return json['message'] as String? ?? 'We have emailed you a 6-digit code.';
  }

  Future<AuthResult> adminSignup({
    required String name,
    required String email,
    required String password,
    required String code,
  }) async {
    final json = await _api.post(
      '/auth/signup',
      body: {
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
        'code': code.trim(),
      },
    );
    return _parse(json);
  }

  /// [idToken] proves the address, so a new host needs no emailed code.
  Future<AuthResult> googleLogin({
    required String idToken,
    required bool asAdmin,
  }) async {
    final json = await _api.post(
      '/auth/google',
      body: {'idToken': idToken, 'role': asAdmin ? 'admin' : 'user'},
    );
    return _parse(json);
  }

  Future<AppUser> me() async {
    final json = await _api.get('/auth/me');
    return AppUser.fromJson(
      (json['user'] as Map<String, dynamic>?) ?? const {},
    );
  }

  Future<AuthResult> updateProfile({
    required String name,
    String? profileImagePath,
  }) async {
    final form = FormData.fromMap({
      'name': name.trim(),
      if (profileImagePath != null)
        'profileImage': await MultipartFile.fromFile(profileImagePath),
    });

    final json = await _api.multipart('/auth/me', form, method: 'PUT');
    return _parse(json);
  }
}
