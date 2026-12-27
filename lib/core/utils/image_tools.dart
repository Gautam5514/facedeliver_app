import 'dart:io';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';

/// Image preparation shared by the selfie flow and the organiser upload flow.
///
/// Compression happens on the device for two reasons: the API rejects selfies
/// over 10 MB and event photos over 20 MB, and a venue's Wi-Fi is usually the
/// slowest link in the chain. The worker downsizes to 1920 px server-side
/// anyway, so sending much more is wasted bandwidth.
class ImageTools {
  const ImageTools._();

  // The SHORT side of the result: a 4:3 selfie is sent at 1707 x 1280. Smaller
  // pictures are never enlarged.
  static const int _selfieShortSide = 1280;
  static const int _photoShortSide = 1920;

  /// Face matching is only as good as this picture, so it keeps its detail.
  /// A phone photo still ends up near 1 MB or less; profile photos allow 2 MB.
  static Future<String> prepareSelfie(String sourcePath) =>
      _compress(sourcePath, shortSide: _selfieShortSide, quality: 90);

  /// Event photos keep more quality — guests download and keep these.
  static Future<String> prepareEventPhoto(String sourcePath) =>
      _compress(sourcePath, shortSide: _photoShortSide, quality: 82);

  static Future<String> _compress(
    String sourcePath, {
    required int shortSide,
    required int quality,
  }) async {
    final directory = await getTemporaryDirectory();
    final target =
        '${directory.path}/fd-${DateTime.now().microsecondsSinceEpoch}-'
        '${sourcePath.hashCode.abs()}.jpg';

    try {
      final result = await FlutterImageCompress.compressAndGetFile(
        sourcePath,
        target,
        quality: quality,
        // Despite reading like limits, these are what BOTH sides stay at or above.
        minWidth: shortSide,
        minHeight: shortSide,
        // HEIC from an iPhone would otherwise reach the server as-is; the face
        // pipeline expects a decodable JPEG.
        format: CompressFormat.jpeg,
        // The plugin turns the pixels upright before it drops the EXIF data.
        keepExif: false,
      );
      if (result != null) return result.path;
    } catch (_) {
      // An unusual codec: sending the original is far better than failing.
    }
    return sourcePath;
  }

  /// Best-effort cleanup of files this class wrote into the temp directory.
  static Future<void> discard(Iterable<String> paths) async {
    for (final path in paths) {
      try {
        final file = File(path);
        if (await file.exists()) await file.delete();
      } catch (_) {
        // A leftover temp file is harmless — the OS reclaims it.
      }
    }
  }
}
