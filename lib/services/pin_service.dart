import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/hasher.dart';

/// Optional quick-unlock PIN (4 digits) for this phone.
/// Stored hashed in secure storage together with the user it belongs to.
/// A wrong PIN never reveals anything; after 5 tries the screen asks for the
/// full password instead.
class PinService {
  PinService([FlutterSecureStorage? s]) : _s = s ?? const FlutterSecureStorage();
  final FlutterSecureStorage _s;

  static const _kUser = 'pin_user_id';
  static const _kSalt = 'pin_salt';
  static const _kHash = 'pin_hash';
  static const length = 4;

  static bool isValidFormat(String pin) => RegExp(r'^\d{4}$').hasMatch(pin);

  Future<bool> isSet() async => (await _s.read(key: _kHash)) != null;

  /// The user this PIN unlocks (null when no PIN is set).
  Future<int?> userId() async => int.tryParse(await _s.read(key: _kUser) ?? '');

  Future<void> setPin(int userId, String pin) async {
    if (!isValidFormat(pin)) throw ArgumentError('PIN must be 4 digits');
    final salt = Hasher.newSalt();
    await _s.write(key: _kUser, value: '$userId');
    await _s.write(key: _kSalt, value: salt);
    await _s.write(key: _kHash, value: Hasher.hash(pin, salt));
  }

  Future<void> clear() async {
    for (final k in [_kUser, _kSalt, _kHash]) {
      await _s.delete(key: k);
    }
  }

  /// Returns the user id when the PIN is right, otherwise null.
  Future<int?> verify(String pin) async {
    final salt = await _s.read(key: _kSalt);
    final hash = await _s.read(key: _kHash);
    final user = await userId();
    if (salt == null || hash == null || user == null) return null;
    return Hasher.equals(hash, Hasher.hash(pin, salt)) ? user : null;
  }
}
