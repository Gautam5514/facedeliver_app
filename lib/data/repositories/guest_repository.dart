import 'package:dio/dio.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../models/gallery_models.dart';
import 'auth_repository.dart';

/// The server found no usable face, so the guest needs a new selfie.
class SelfieRejectedException extends ApiException {
  /// [message] is the server's own reason, which older servers do not send.
  SelfieRejectedException([String? message])
    : super(
        message == null || message.trim().isEmpty
            ? 'We could not find a clear face in that selfie. Please take '
                  'another one in good light, facing the camera.'
            : message.trim(),
      );
}

class GuestRepository {
  GuestRepository(this._api);

  final ApiClient _api;

  /// The event's name, or null when the server is certain the code is wrong.
  /// Any other problem falls back to the code, so a weak signal at the venue
  /// never blocks a guest.
  Future<String?> eventName(String code) async {
    try {
      final json = await _api.get(
        '/guests/events/${Uri.encodeComponent(code)}',
      );
      final name = (json['event'] as Map<String, dynamic>?)?['name'] as String?;
      return name == null || name.trim().isEmpty ? code : name.trim();
    } on ApiException catch (error) {
      return error.isNotFound ? null : code;
    }
  }

  /// Unauthenticated: a guest registers by scanning the event QR code.
  /// `eventId` here is the public `Event.code`, not the document id.
  ///
  /// Consent is checked before anything else server-side — sending it as the
  /// string "true" matches how the web form serialises it.
  ///
  /// With [googleIdToken] the server takes the name and address from Google
  /// and answers with a session, because Google has proven the address.
  Future<AuthResult?> register({
    required String name,
    required String email,
    required String eventCode,
    required String selfiePath,
    String? googleIdToken,
  }) async {
    final form = FormData.fromMap({
      'name': name.trim(),
      'email': email.trim().toLowerCase(),
      'eventId': eventCode.trim(),
      'consentGiven': 'true',
      'idToken': ?googleIdToken,
      'selfie': await MultipartFile.fromFile(
        selfiePath,
        filename: 'selfie.jpg',
      ),
    });

    final json = await _api.multipart('/guests/register', form);
    await _confirmSelfie(json['registrationId'] as String?);
    return json['token'] == null ? null : parseAuthResult(json);
  }

  /// The selfie is checked in the background. Wait briefly so that a bad one can
  /// be retaken on the spot; when the server is busy, carry on and let it email
  /// the guest if there is a problem.
  Future<void> _confirmSelfie(String? registrationId) async {
    if (registrationId == null) return;
    for (var attempt = 0; attempt < 10; attempt++) {
      await Future<void>.delayed(const Duration(seconds: 2));
      final Map<String, dynamic> json;
      try {
        json = await _api.get('/guests/registrations/$registrationId');
      } on ApiException {
        return; // Already registered; a failed check must not look like an error.
      }
      final status = json['status'];
      if (status == 'ready') return;
      if (status == 'no_face' || status == 'failed') {
        final message = json['message'];
        throw SelfieRejectedException(message is String ? message : null);
      }
    }
  }

  Future<GuestGallery> myGallery() async {
    final json = await _api.get('/guests/matches/me');
    return GuestGallery.fromJson(json);
  }

  /// Resolves a downloadable Cloudinary URL and records the download for the
  /// organiser's delivery analytics.
  Future<String> resolveDownloadUrl(String photoId) async {
    final json = await _api.post('/guests/photos/$photoId/download');
    final url = (json['url'] as String? ?? '').trim();
    if (url.isEmpty) {
      throw StateError('The server did not return a photo URL.');
    }
    return url;
  }

  Future<List<int>> photoBytes(String url) =>
      _api.bytes(url, absoluteUrl: true);

  /// Server builds the archive in memory, so this can take a while on a large
  /// gallery — progress is surfaced to the caller.
  Future<List<int>> downloadAllZip({
    void Function(int received, int total)? onProgress,
  }) => _api.bytes('/guests/photos/download-all', onProgress: onProgress);

  /// Right to erasure: removes selfies, face descriptors, matches and download
  /// history across every event this email registered for.
  Future<String> deleteMyData() async {
    final json = await _api.delete('/guests/me');
    return (json['message'] as String?)?.trim().isNotEmpty == true
        ? (json['message'] as String).trim()
        : 'All your personal data has been permanently deleted.';
  }
}
