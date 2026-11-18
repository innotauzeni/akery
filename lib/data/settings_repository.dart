import 'package:sqflite/sqflite.dart';

import '../core/constants.dart';
import '../core/db_helper.dart';

/// Simple key/value store for non-secret settings (shop name, template, ...).
/// Secrets such as the API key go in flutter_secure_storage (phase 8).
class SettingsRepository {
  SettingsRepository([DbHelper? helper]) : _helper = helper ?? DbHelper.instance;
  final DbHelper _helper;

  Future<String?> get(String key) async {
    final db = await _helper.database;
    final rows = await db.query(T.settings, where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> set(String key, String value) async {
    final db = await _helper.database;
    await db.insert(T.settings, {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<String, String>> all() async {
    final db = await _helper.database;
    final rows = await db.query(T.settings);
    return {for (final r in rows) r['key'] as String: (r['value'] as String?) ?? ''};
  }
}

/// Setting keys.
class SK {
  static const shopName = 'shop_name';
  static const ownerPhone = 'owner_phone';
  static const currencySymbol = 'currency_symbol';
  static const creditDays = 'credit_days';
  static const reminderTemplate = 'reminder_template';
  static const categories = 'categories'; // comma separated
  static const lastSynced = 'last_synced';
  static const lastBackup = 'last_backup';
  static const fiscalApiUrl = 'fiscal_api_url';
  static const fiscalCompany = 'fiscal_company';
  static const fiscalUser = 'fiscal_user';
  static const fiscalCurrency = 'fiscal_currency';
  static const fiscalLastPush = 'fiscal_last_push';
  static const apiUrl = 'api_url'; // the API key itself lives in secure storage
  static const dailyNotify = 'daily_notify'; // '1' / '0'
  static const dailyReport = 'daily_report'; // '1' / '0'
  static const notifyHour = 'notify_hour';
  static const notifyMinute = 'notify_minute';
}
