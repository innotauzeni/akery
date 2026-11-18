import '../core/constants.dart';
import '../core/db_helper.dart';
import '../models/customer.dart';
import 'sync_queue_repository.dart';

/// A customer plus how much they currently owe (cents).
class CustomerBalance {
  final Customer customer;
  final int totalOwing;
  final int overdue; // part of totalOwing that is past its due date
  const CustomerBalance(this.customer, this.totalOwing, [this.overdue = 0]);
}

class CustomerRepository {
  CustomerRepository([DbHelper? helper]) : _helper = helper ?? DbHelper.instance;
  final DbHelper _helper;

  Future<List<Customer>> getAll({String? search}) async {
    final db = await _helper.database;
    final hasQ = search != null && search.trim().isNotEmpty;
    final rows = await db.query(T.customers,
        where: hasQ ? 'name LIKE ? OR phone LIKE ?' : null,
        whereArgs: hasQ ? ['%${search.trim()}%', '%${search.trim()}%'] : null,
        orderBy: 'name COLLATE NOCASE');
    return rows.map(Customer.fromMap).toList();
  }

  Future<Customer?> getById(int id) async {
    final db = await _helper.database;
    final rows = await db.query(T.customers, where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Customer.fromMap(rows.first);
  }

  /// Every customer with their total owing, biggest debt first.
  Future<List<CustomerBalance>> withBalances() async {
    final db = await _helper.database;
    final rows = await db.rawQuery('''
      SELECT c.*,
        COALESCE(SUM(s.balance_due), 0) AS owing,
        COALESCE(SUM(CASE WHEN s.status = 'overdue' THEN s.balance_due ELSE 0 END), 0) AS overdue
      FROM ${T.customers} c
      LEFT JOIN ${T.sales} s ON s.customer_id = c.id
      GROUP BY c.id
      ORDER BY owing DESC, c.name COLLATE NOCASE
    ''');
    return rows
        .map((r) => CustomerBalance(Customer.fromMap(r), (r['owing'] as int?) ?? 0,
            (r['overdue'] as int?) ?? 0))
        .toList();
  }

  Future<int> insert(Customer c) async {
    final db = await _helper.database;
    return db.transaction((txn) async {
      final id = await txn.insert(T.customers, c.toMap());
      await SyncQueueRepository.enqueue(txn,
          entityType: T.customers,
          entityId: id,
          action: SyncAction.create,
          payload: {...c.toMap(), 'id': id});
      return id;
    });
  }

  Future<void> update(Customer c) async {
    final db = await _helper.database;
    await db.transaction((txn) async {
      await txn.update(T.customers, {...c.toMap(), 'synced': 0},
          where: 'id = ?', whereArgs: [c.id]);
      await SyncQueueRepository.enqueue(txn,
          entityType: T.customers,
          entityId: c.id!,
          action: SyncAction.update,
          payload: c.toMap());
    });
  }

  /// Fails (FK) if the customer has sales; the UI should explain that.
  Future<void> delete(int id) async {
    final db = await _helper.database;
    await db.transaction((txn) async {
      await txn.delete(T.customers, where: 'id = ?', whereArgs: [id]);
      await SyncQueueRepository.enqueue(txn,
          entityType: T.customers,
          entityId: id,
          action: SyncAction.delete,
          payload: {'id': id});
    });
  }
}
