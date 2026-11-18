import '../core/constants.dart';
import '../core/db_helper.dart';
import '../models/reminder_log.dart';

class ReminderLogRepository {
  ReminderLogRepository([DbHelper? helper]) : _helper = helper ?? DbHelper.instance;
  final DbHelper _helper;

  Future<int> insert(ReminderLog log) async {
    final db = await _helper.database;
    return db.insert(T.remindersLog, log.toMap());
  }

  Future<List<ReminderLog>> forCustomer(int customerId) async {
    final db = await _helper.database;
    final rows = await db.query(T.remindersLog,
        where: 'customer_id = ?', whereArgs: [customerId], orderBy: 'sent_at DESC');
    return rows.map(ReminderLog.fromMap).toList();
  }
}
