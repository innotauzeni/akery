

import '../core/constants.dart';
import '../core/hasher.dart';
import '../data/settings_repository.dart';
import '../data/user_repository.dart';
import '../models/app_user.dart';

/// Local (offline) accounts. Nothing leaves the phone. Passwords are never
/// stored: only a random salt + iterated HMAC-SHA256 hash.
///
/// The first account is the OWNER (back office). The owner can then add STAFF
/// (front office) who may only sell.
class AuthService {
  AuthService({UserRepository? users, SettingsRepository? settings})
      : _users = users ?? UserRepository(),
        _settings = settings ?? SettingsRepository();

  final UserRepository _users;
  final SettingsRepository _settings;


  Future<bool> hasAccount() async => await _users.count() > 0;

  Future<List<AppUser>> users() => _users.all();

  Future<AppUser> registerOwner({
    required String name,
    required String shopName,
    required String email,
    required String password,
  }) async {
    if (await hasAccount()) throw StateError('An owner account already exists');
    await _settings.set(SK.shopName, shopName.trim());
    return _create(name, email, password, UserRole.owner);
  }

  Future<AppUser> addStaff({
    required String name,
    required String email,
    required String password,
  }) =>
      _create(name, email, password, UserRole.staff);

  /// Returns the user when email + password match and the account is active.
  Future<AppUser?> login(String email, String password) async {
    final row = await _users.rowByEmail(email);
    if (row == null) return null;
    final ok = _constantTimeEquals(
        row['password_hash'] as String, _hash(password, row['salt'] as String));
    if (!ok) return null;
    final user = AppUser.fromMap(row);
    return user.active ? user : null;
  }

  Future<void> resetPassword(int userId, String newPassword) {
    final salt = _randomSalt();
    return _users.setPassword(userId, salt, _hash(newPassword, salt));
  }

  Future<void> setActive(int userId, bool active) => _users.setActive(userId, active);

  Future<AppUser> _create(
      String name, String email, String password, UserRole role) async {
    if (await _users.rowByEmail(email) != null) {
      throw StateError('That email is already used');
    }
    final salt = _randomSalt();
    final id = await _users.insert(
        name: name, email: email, role: role, salt: salt, hash: _hash(password, salt));
    return AppUser(
        id: id,
        name: name.trim(),
        email: email.trim().toLowerCase(),
        role: role,
        createdAt: DateTime.now());
  }

  String _randomSalt() => Hasher.newSalt();
  String _hash(String password, String salt) => Hasher.hash(password, salt);
  bool _constantTimeEquals(String a, String b) => Hasher.equals(a, b);

  /// Active user by id (used by the PIN unlock), or null.
  Future<AppUser?> userById(int id) async {
    for (final u in await _users.all()) {
      if (u.id == id) return u.active ? u : null;
    }
    return null;
  }
}
