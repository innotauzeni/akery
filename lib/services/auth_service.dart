import '../core/constants.dart';
import '../core/hasher.dart';
import '../data/settings_repository.dart';
import '../data/user_repository.dart';
import '../models/app_user.dart';

/// Local (offline) accounts. Nothing leaves the phone. Passwords are never
/// stored: only a random salt + iterated HMAC-SHA256 hash.
///
/// People log in with a short username OR their email. The first account is the
/// OWNER (back office); the owner can add STAFF (front office) who may only sell.
class AuthService {
  AuthService({UserRepository? users, SettingsRepository? settings})
      : _users = users ?? UserRepository(),
        _settings = settings ?? SettingsRepository();

  final UserRepository _users;
  final SettingsRepository _settings;

  /// 3-20 letters, numbers, dot, dash or underscore. No "@" (that would look like an email).
  static String? usernameError(String? value, {bool required = true}) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return required ? 'Choose a username' : null;
    if (!RegExp(r'^[A-Za-z0-9._-]{3,20}$').hasMatch(v)) {
      return '3-20 letters or numbers (no spaces or @)';
    }
    return null;
  }

  Future<bool> hasAccount() async => await _users.count() > 0;

  Future<List<AppUser>> users() => _users.all();

  Future<AppUser> registerOwner({
    required String name,
    required String shopName,
    required String email,
    required String password,
    String? username,
  }) async {
    if (await hasAccount()) throw StateError('An owner account already exists');
    await _settings.set(SK.shopName, shopName.trim());
    return _create(name, email, password, UserRole.owner, username);
  }

  Future<AppUser> addStaff({
    required String name,
    required String email,
    required String password,
    String? username,
  }) =>
      _create(name, email, password, UserRole.staff, username);

  /// [identifier] is the username or the email. Returns the user when the password matches
  /// and the account is active.
  Future<AppUser?> login(String identifier, String password) async {
    final row = await _users.rowByLogin(identifier);
    if (row == null) return null;
    final ok = Hasher.equals(
        row['password_hash'] as String, Hasher.hash(password, row['salt'] as String));
    if (!ok) return null;
    final user = AppUser.fromMap(row);
    return user.active ? user : null;
  }

  /// Sets (or clears) a person's username. Throws [StateError] with a readable message.
  Future<void> changeUsername(int userId, String? username) async {
    final v = (username ?? '').trim();
    final err = usernameError(v, required: false);
    if (err != null) throw StateError(err);
    if (v.isNotEmpty && await _users.usernameTaken(v, exceptId: userId)) {
      throw StateError('That username is already taken');
    }
    await _users.setUsername(userId, v.isEmpty ? null : v);
  }

  /// Changes a password after checking the current one.
  Future<void> changePassword(int userId, String current, String next) async {
    final row = await _users.rowById(userId);
    if (row == null) throw StateError('Account not found');
    if (!Hasher.equals(row['password_hash'] as String, Hasher.hash(current, row['salt'] as String))) {
      throw StateError('The current password is not correct');
    }
    if (next.length < 6) throw StateError('The new password must be at least 6 characters');
    await resetPassword(userId, next);
  }

  Future<void> resetPassword(int userId, String newPassword) {
    final salt = Hasher.newSalt();
    return _users.setPassword(userId, salt, Hasher.hash(newPassword, salt));
  }

  Future<void> setActive(int userId, bool active) => _users.setActive(userId, active);

  Future<AppUser> _create(
      String name, String email, String password, UserRole role, String? username) async {
    if (await _users.rowByEmail(email) != null) {
      throw StateError('That email is already used');
    }
    final u = (username ?? '').trim();
    final err = usernameError(u, required: false);
    if (err != null) throw StateError(err);
    if (u.isNotEmpty && await _users.usernameTaken(u)) {
      throw StateError('That username is already taken');
    }
    final salt = Hasher.newSalt();
    final id = await _users.insert(
        name: name,
        email: email,
        username: u,
        role: role,
        salt: salt,
        hash: Hasher.hash(password, salt));
    return AppUser(
        id: id,
        name: name.trim(),
        email: email.trim().toLowerCase(),
        username: u.isEmpty ? null : u,
        role: role,
        createdAt: DateTime.now());
  }

  /// Active user by id (used by the PIN unlock), or null.
  Future<AppUser?> userById(int id) async {
    for (final u in await _users.all()) {
      if (u.id == id) return u.active ? u : null;
    }
    return null;
  }
}
