import '../core/constants.dart';
import '../core/db_helper.dart';
import '../models/app_user.dart';

class UserRepository {
  UserRepository([DbHelper? helper]) : _helper = helper ?? DbHelper.instance;
  final DbHelper _helper;

  Future<int> count() async {
    final db = await _helper.database;
    final r = await db.rawQuery('SELECT COUNT(*) AS c FROM ${T.users}');
    return (r.first['c'] as int?) ?? 0;
  }

  Future<List<AppUser>> all() async {
    final db = await _helper.database;
    final rows = await db.query(T.users, orderBy: 'role ASC, name COLLATE NOCASE');
    return rows.map(AppUser.fromMap).toList();
  }

  /// Raw row incl. salt + hash (only for the auth service).
  Future<Map<String, Object?>?> rowByEmail(String email) async {
    final db = await _helper.database;
    final rows = await db.query(T.users,
        where: 'email = ?', whereArgs: [email.trim().toLowerCase()]);
    return rows.isEmpty ? null : rows.first;
  }

  Future<int> insert({
    required String name,
    required String email,
    required UserRole role,
    required String salt,
    required String hash,
  }) async {
    final db = await _helper.database;
    return db.insert(T.users, {
      'name': name.trim(),
      'email': email.trim().toLowerCase(),
      'role': role.name,
      'salt': salt,
      'password_hash': hash,
      'active': 1,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> setPassword(int id, String salt, String hash) async {
    final db = await _helper.database;
    await db.update(T.users, {'salt': salt, 'password_hash': hash},
        where: 'id = ?', whereArgs: [id]);
  }

  Future<void> setActive(int id, bool active) async {
    final db = await _helper.database;
    await db.update(T.users, {'active': active ? 1 : 0},
        where: 'id = ?', whereArgs: [id]);
  }
}
