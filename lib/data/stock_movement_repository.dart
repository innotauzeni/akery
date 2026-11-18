import 'package:sqflite/sqflite.dart';

import '../core/constants.dart';
import '../core/db_helper.dart';
import '../models/stock_movement.dart';
import 'sync_queue_repository.dart';

class StockMovementRepository {
  StockMovementRepository([DbHelper? helper]) : _helper = helper ?? DbHelper.instance;
  final DbHelper _helper;

  /// Inserts a movement + its sync row. Use inside an existing transaction.
  static Future<int> insertInTxn(DatabaseExecutor txn, StockMovement m) async {
    final id = await txn.insert(T.stockMovements, m.toMap());
    await SyncQueueRepository.enqueue(txn,
        entityType: T.stockMovements,
        entityId: id,
        action: SyncAction.create,
        payload: {...m.toMap(), 'id': id});
    return id;
  }

  Future<List<StockMovement>> forProduct(int productId) async {
    final db = await _helper.database;
    final rows = await db.query(T.stockMovements,
        where: 'product_id = ?', whereArgs: [productId], orderBy: 'date DESC, id DESC');
    return rows.map(StockMovement.fromMap).toList();
  }

  Future<List<StockMovement>> between(DateTime from, DateTime to) async {
    final db = await _helper.database;
    final rows = await db.query(T.stockMovements,
        where: 'date >= ? AND date < ?',
        whereArgs: [from.toIso8601String(), to.toIso8601String()],
        orderBy: 'date DESC');
    return rows.map(StockMovement.fromMap).toList();
  }
}
