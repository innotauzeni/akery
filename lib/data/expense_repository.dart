import '../core/constants.dart';
import '../core/db_helper.dart';
import '../models/expense.dart';
import 'sync_queue_repository.dart';

class ExpenseRepository {
  ExpenseRepository([DbHelper? helper]) : _helper = helper ?? DbHelper.instance;
  final DbHelper _helper;

  Future<List<Expense>> between(DateTime from, DateTime to) async {
    final db = await _helper.database;
    final rows = await db.query(T.expenses,
        where: 'date >= ? AND date < ?',
        whereArgs: [from.toIso8601String(), to.toIso8601String()],
        orderBy: 'date DESC');
    return rows.map(Expense.fromMap).toList();
  }

  Future<int> totalBetween(DateTime from, DateTime to) async {
    final db = await _helper.database;
    final r = await db.rawQuery(
        'SELECT COALESCE(SUM(amount),0) AS v FROM ${T.expenses} WHERE date >= ? AND date < ?',
        [from.toIso8601String(), to.toIso8601String()]);
    return (r.first['v'] as int?) ?? 0;
  }

  Future<int> insert(Expense e) async {
    final db = await _helper.database;
    return db.transaction((txn) async {
      final id = await txn.insert(T.expenses, e.toMap());
      await SyncQueueRepository.enqueue(txn,
          entityType: T.expenses,
          entityId: id,
          action: SyncAction.create,
          payload: {...e.toMap(), 'id': id});
      return id;
    });
  }

  Future<void> update(Expense e) async {
    final db = await _helper.database;
    await db.transaction((txn) async {
      await txn.update(T.expenses, {...e.toMap(), 'synced': 0},
          where: 'id = ?', whereArgs: [e.id]);
      await SyncQueueRepository.enqueue(txn,
          entityType: T.expenses,
          entityId: e.id!,
          action: SyncAction.update,
          payload: e.toMap());
    });
  }

  Future<void> delete(int id) async {
    final db = await _helper.database;
    await db.transaction((txn) async {
      await txn.delete(T.expenses, where: 'id = ?', whereArgs: [id]);
      await SyncQueueRepository.enqueue(txn,
          entityType: T.expenses,
          entityId: id,
          action: SyncAction.delete,
          payload: {'id': id});
    });
  }
}
