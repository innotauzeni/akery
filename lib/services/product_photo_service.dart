import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

class PhotoTooLargeException implements Exception {
  final String message;
  const PhotoTooLargeException(this.message);
  @override
  String toString() => message;
}

/// Picks a photo from the camera or gallery and makes it small.
///
/// The phone's own picker shrinks it while choosing (native code, so it is fast and never
/// decodes a 12-megapixel picture in Dart): at most 512 px on the long side, JPEG quality 70.
/// That is typically 30-60 KB, so a hundred products add only a few MB to the database.
class ProductPhotoService {
  static const maxSide = 512.0;
  static const quality = 70;

  /// A photo that is still bigger than this after shrinking (for example a large PNG) is refused.
  static const maxBytes = 300 * 1024;

  final ImagePicker _picker;
  ProductPhotoService([ImagePicker? picker]) : _picker = picker ?? ImagePicker();

  /// Returns null when the user cancels. Throws [PhotoTooLargeException] if it is still too big.
  Future<Uint8List?> pick(ImageSource source) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: maxSide,
      maxHeight: maxSide,
      imageQuality: quality,
      requestFullMetadata: false,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    return checkSize(bytes);
  }

  static Uint8List checkSize(Uint8List bytes) {
    if (bytes.length > maxBytes) {
      throw PhotoTooLargeException(
          'That picture is too large (${(bytes.length / 1024).round()} KB). Choose a smaller one, or take a new photo.');
    }
    return bytes;
  }
}
