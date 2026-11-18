import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../core/constants.dart';
import '../core/db_helper.dart';
import '../models/sync_queue_item.dart';
import '../services/sync_service.dart';

/// Outbox for the accounting system. Every write to a synced table calls
/// [enqueue] with the SAME transaction so data is never lost or out of step.
class SyncQueueRepository implements SyncStore {
  SyncQueueRepository([DbHelper? helper]) : _helper = helper ?? DbHelper.instance;
  final DbHelper _helper;

  /// Call inside a transaction: `await SyncQueueRepository.enqueue(txn, ...)`.
  static Future<void> enqueue(
    DatabaseExecutor db, {
    required String entityType,
    required int entityId,
    required SyncAction action,
    required Map<String, Object?> payload,
  }) async {
    await db.insert(
      T.syncQueue,
      SyncQueueItem(
        entityType: entityType,
        entityId: entityId,
        action: action,
        payloadJson: jsonEncode(payload),
        createdAt: DateTime.now(),
      ).toMap(),
    );
  }

  /// Oldest first, so the server receives events in order.
  @override
  Future<List<SyncQueueItem>> pending({int limit = 100}) async {
    final db = await _helper.database;
    final rows = await db.query(T.syncQueue, orderBy: 'id ASC', limit: limit);
    return rows.map(SyncQueueItem.fromMap).toList();
  }

  Future<int> count() async {
    final db = await _helper.database;
    return Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM ${T.syncQueue}')) ??
        0;
  }

  /// On success: remove the queue row and flag the record as synced.
  @override
  Future<void> markSuccess(SyncQueueItem item) async {
    final db = await _helper.database;
    await db.transaction((txn) async {
      await txn.delete(T.syncQueue, where: 'id = ?', whereArgs: [item.id]);
      if (item.action != SyncAction.delete) {
        await txn.update(item.entityType, {'synced': 1},
            where: 'id = ?', whereArgs: [item.entityId]);
      }
    });
  }

  /// On failure: keep the row, bump attempts, store the error.
  @override
  Future<void> markFailure(SyncQueueItem item, String error) async {
    final db = await _helper.database;
    await db.rawUpdate(
      'UPDATE ${T.syncQueue} SET attempts = attempts + 1, last_error = ?, '
      'last_attempt_at = ? WHERE id = ?',
      [error, DateTime.now().toIso8601String(), item.id],
    );
  }
}
