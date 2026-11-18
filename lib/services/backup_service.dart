import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../core/db_helper.dart';
import '../data/settings_repository.dart';

class BackupException implements Exception {
  final String message;
  const BackupException(this.message);
  @override
  String toString() => message;
}

/// Export and restore the whole database (one SQLite file).
class BackupService {
  BackupService({DbHelper? helper, SettingsRepository? settings})
      : _helper = helper ?? DbHelper.instance,
        _settings = settings ?? SettingsRepository();

  final DbHelper _helper;
  final SettingsRepository _settings;

  static const requiredTables = [
    'products',
    'customers',
    'sales',
    'sale_items',
    'payments',
    'stock_movements',
    'sync_queue',
  ];

  static String backupFileName(DateTime now, {String prefix = 'akery_backup'}) =>
      '${prefix}_${DateFormat('yyyyMMdd_HHmm').format(now)}.db';

  Future<Directory> _backupDir() async {
    final dir = Directory(p.join((await getApplicationDocumentsDirectory()).path, 'backups'));
    await dir.create(recursive: true);
    return dir;
  }

  /// Writes a consistent copy of the database to the app's backups folder.
  Future<File> exportBackup({DateTime? now}) async {
    final time = now ?? DateTime.now();
    final db = await _helper.database;
    // fold any write-ahead log into the main file so the copy is complete
    await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
    final dest = File(p.join((await _backupDir()).path, backupFileName(time)));
    await File(await _helper.path).copy(dest.path);
    await _settings.set(SK.lastBackup, time.toIso8601String());
    return dest;
  }

  Future<DateTime?> lastBackup() async {
    final v = await _settings.get(SK.lastBackup);
    return v == null ? null : DateTime.tryParse(v);
  }

  /// Throws [BackupException] unless [file] is a database made by this app.
  Future<void> validate(File file) async {
    if (!await file.exists()) throw const BackupException('That file could not be found.');
    Database? db;
    try {
      db = await openDatabase(file.path, readOnly: true, singleInstance: false);
      final rows =
          await db.rawQuery("SELECT name FROM sqlite_master WHERE type = 'table'");
      final tables = rows.map((r) => r['name'] as String).toSet();
      final missing = requiredTables.where((t) => !tables.contains(t)).toList();
      if (missing.isNotEmpty) {
        throw const BackupException('This is not an Akery Shop backup file.');
      }
      final version = await db.getVersion();
      if (version > DbHelper.schemaVersion) {
        throw const BackupException(
            'This backup was made by a newer version of the app. Update the app first.');
      }
    } on BackupException {
      rethrow;
    } catch (_) {
      throw const BackupException('This is not a valid backup file.');
    } finally {
      await db?.close();
    }
  }

  /// Replaces ALL current data with the backup. The current data is first saved
  /// to backups/before_restore_*.db so a mistake can be undone.
  Future<void> restore(File file) async {
    await validate(file);
    final dir = await _backupDir();
    final livePath = await _helper.path;

    // safety copy of what is there now
    final db = await _helper.database;
    await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
    await File(livePath)
        .copy(p.join(dir.path, backupFileName(DateTime.now(), prefix: 'before_restore')));

    await _helper.close();
    for (final suffix in ['-wal', '-shm', '-journal']) {
      final side = File('$livePath$suffix');
      if (await side.exists()) await side.delete();
    }
    await file.copy(livePath);
    await _helper.database; // reopen (older backups are upgraded automatically)
  }
}
