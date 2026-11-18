import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Salted, iterated HMAC-SHA256 hashing for passwords and PINs.
/// Secrets are never stored, only (salt, hash).
class Hasher {
  static const _iterations = 10000;

  static String newSalt() {
    final r = Random.secure();
    return base64Url.encode(List<int>.generate(16, (_) => r.nextInt(256)));
  }

  static String hash(String secret, String salt) {
    final hmac = Hmac(sha256, utf8.encode(salt));
    var digest = hmac.convert(utf8.encode(secret)).bytes;
    for (var i = 1; i < _iterations; i++) {
      digest = hmac.convert(digest).bytes;
    }
    return base64Url.encode(digest);
  }

  /// Compares without stopping at the first difference.
  static bool equals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
