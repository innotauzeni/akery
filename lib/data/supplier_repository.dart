import 'package:sqflite/sqflite.dart';

import '../core/constants.dart';
import '../core/db_helper.dart';
import '../models/supplier.dart';
import 'sync_queue_repository.dart';

class SupplierBalance {
  final Supplier supplier;
  final int owing; // cents still to pay
  final int overdue; // part of owing that is past its due date
  const SupplierBalance(this.supplier, this.owing, [this.overdue = 0]);
}

class SupplierException implements Exception {
  final String message;
  const SupplierException(this.message);
  @override
  String toString() => message;
}

/// Suppliers and what you owe them. Every change also goes in the sync queue, in the same transaction.
class SupplierRepository {
  SupplierRepository([DbHelper? helper]) : _helper = helper ?? DbHelper.instance;
  final DbHelper _helper;

  Future<List<SupplierBalance>> withBalances() async {
    final db = await _helper.database;
    final today = DateTime.now();
    final startOfToday = DateTime(today.year, today.month, today.day).toIso8601String();
    final rows = await db.rawQuery('''
      SELECT s.*,
        COALESCE(SUM(b.total_amount - b.amount_paid), 0) AS owing,
        COALESCE(SUM(CASE WHEN b.due_date IS NOT NULL AND b.due_date < ? AND b.total_amount > b.amount_paid
                          THEN b.total_amount - b.amount_paid ELSE 0 END), 0) AS overdue
      FROM ${T.suppliers} s LEFT JOIN ${T.supplierBills} b ON b.supplier_id = s.id
      GROUP BY s.id ORDER BY owing DESC, s.name COLLATE NOCASE
    ''', [startOfToday]);
    return [
      for (final r in rows) SupplierBalance(Supplier.fromMap(r), (r['owing'] as int?) ?? 0, (r['overdue'] as int?) ?? 0)
    ];
  }

  /// For when you owe money but do not know (or do not want to type) who the supplier is.
  /// The placeholder can be renamed later.
  Future<int> unknownSupplierId() async {
    const name = 'Unknown supplier';
    final db = await _helper.database;
    final rows = await db.query(T.suppliers, where: 'name = ?', whereArgs: [name], limit: 1);
    if (rows.isNotEmpty) return rows.first['id'] as int;
    return insert(Supplier(name: name, createdAt: DateTime.now()));
  }

  Future<int> totalOwed() async {
    final db = await _helper.database;
    final r = await db.rawQuery('SELECT COALESCE(SUM(total_amount - amount_paid), 0) AS v FROM ${T.supplierBills}');
    return (r.first['v'] as int?) ?? 0;
  }

  Future<Supplier?> getById(int id) async {
    final db = await _helper.database;
    final rows = await db.query(T.suppliers, where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Supplier.fromMap(rows.first);
  }

  Future<int> insert(Supplier s) async {
    if (s.name.trim().isEmpty) throw const SupplierException("Type the supplier's name.");
    final db = await _helper.database;
    return db.transaction((txn) async {
      final id = await txn.insert(T.suppliers, s.toMap());
      await SyncQueueRepository.enqueue(txn,
          entityType: T.suppliers, entityId: id, action: SyncAction.create, payload: {...s.toMap(), 'id': id});
      return id;
    });
  }

  Future<void> update(Supplier s) async {
    if (s.name.trim().isEmpty) throw const SupplierException("Type the supplier's name.");
    final db = await _helper.database;
    await db.transaction((txn) async {
      await txn.update(T.suppliers, {...s.toMap(), 'synced': 0}, where: 'id = ?', whereArgs: [s.id]);
      await SyncQueueRepository.enqueue(txn,
          entityType: T.suppliers, entityId: s.id!, action: SyncAction.update, payload: s.toMap());
    });
  }

  /// A supplier that has bills cannot be deleted (the history of what you bought and paid must stay).
  Future<void> delete(int id) async {
    final db = await _helper.database;
    await db.transaction((txn) async {
      final n = Sqflite.firstIntValue(
          await txn.rawQuery('SELECT COUNT(*) FROM ${T.supplierBills} WHERE supplier_id = ?', [id]));
      if ((n ?? 0) > 0) throw const SupplierException('This supplier has purchases recorded, so it cannot be deleted.');
      await txn.delete(T.suppliers, where: 'id = ?', whereArgs: [id]);
      await SyncQueueRepository.enqueue(txn,
          entityType: T.suppliers, entityId: id, action: SyncAction.delete, payload: {'id': id});
    });
  }

  /// Records a purchase. Use [insertBillInTxn] to do it inside another transaction (for example with stock entry).
  Future<int> addBill(SupplierBill b, {String method = 'cash'}) async {
    final db = await _helper.database;
    return db.transaction((txn) => insertBillInTxn(txn, b, method: method));
  }

  static Future<int> insertBillInTxn(DatabaseExecutor txn, SupplierBill b, {String method = 'cash'}) async {
    if (b.total <= 0) throw const SupplierException('The amount must be more than zero.');
    if (b.paid < 0 || b.paid > b.total) throw const SupplierException('The amount paid cannot be more than the total.');
    // the paid amount is recorded as a payment, so the history adds up
    final id = await txn.insert(
        T.supplierBills,
        SupplierBill(supplierId: b.supplierId, date: b.date, total: b.total, paid: 0, dueDate: b.dueDate, note: b.note)
            .toMap());
    await SyncQueueRepository.enqueue(txn,
        entityType: T.supplierBills,
        entityId: id,
        action: SyncAction.create,
        payload: {...b.toMap(), 'id': id, 'amount_paid': b.paid});
    if (b.paid > 0) {
      await _payInTxn(txn, billId: id, supplierId: b.supplierId, amount: b.paid, method: method, date: b.date);
    }
    return id;
  }

  /// Pays one bill (part or all). Returns the new payment id.
  Future<int> payBill(int billId, int amount, {String method = 'cash', DateTime? date}) async {
    final db = await _helper.database;
    return db.transaction((txn) async {
      final rows = await txn.query(T.supplierBills, where: 'id = ?', whereArgs: [billId]);
      if (rows.isEmpty) throw const SupplierException('That purchase was not found.');
      final bill = SupplierBill.fromMap(rows.first);
      return _payInTxn(txn,
          billId: billId, supplierId: bill.supplierId, amount: amount, method: method, date: date ?? DateTime.now());
    });
  }

  /// Pays a supplier a lump sum, settling the oldest bills first. Returns how many bills were touched.
  Future<int> paySupplier(int supplierId, int amount, {String method = 'cash', DateTime? date}) async {
    if (amount <= 0) throw const SupplierException('The amount must be more than zero.');
    final db = await _helper.database;
    return db.transaction((txn) async {
      final rows = await txn.query(T.supplierBills,
          where: 'supplier_id = ? AND total_amount > amount_paid', whereArgs: [supplierId], orderBy: 'date, id');
      final owed = rows.fold<int>(0, (a, r) => a + SupplierBill.fromMap(r).balance);
      if (amount > owed) throw SupplierException('You only owe this supplier ${_money(owed)}.');
      var left = amount;
      var touched = 0;
      for (final r in rows) {
        if (left <= 0) break;
        final bill = SupplierBill.fromMap(r);
        final part = left < bill.balance ? left : bill.balance;
        await _payInTxn(txn,
            billId: bill.id!, supplierId: supplierId, amount: part, method: method, date: date ?? DateTime.now());
        left -= part;
        touched++;
      }
      return touched;
    });
  }

  static String _money(int cents) => (cents / 100).toStringAsFixed(2);

  static Future<int> _payInTxn(
    DatabaseExecutor txn, {
    required int billId,
    required int supplierId,
    required int amount,
    required String method,
    required DateTime date,
  }) async {
    if (amount <= 0) throw const SupplierException('The amount must be more than zero.');
    final rows = await txn.query(T.supplierBills, where: 'id = ?', whereArgs: [billId]);
    final bill = SupplierBill.fromMap(rows.first);
    if (amount > bill.balance) {
      throw SupplierException('Only ${_money(bill.balance)} is still owing on this purchase.');
    }
    final p = SupplierPayment(billId: billId, supplierId: supplierId, amount: amount, date: date, method: method);
    final pid = await txn.insert(T.supplierPayments, p.toMap());
    await txn.update(T.supplierBills, {'amount_paid': bill.paid + amount, 'synced': 0}, where: 'id = ?', whereArgs: [billId]);
    await SyncQueueRepository.enqueue(txn,
        entityType: T.supplierPayments, entityId: pid, action: SyncAction.create, payload: {...p.toMap(), 'id': pid});
    return pid;
  }

  Future<List<SupplierBill>> billsFor(int supplierId) async {
    final db = await _helper.database;
    final rows =
        await db.query(T.supplierBills, where: 'supplier_id = ?', whereArgs: [supplierId], orderBy: 'date DESC, id DESC');
    return rows.map(SupplierBill.fromMap).toList();
  }

  Future<List<SupplierPayment>> paymentsFor(int supplierId) async {
    final db = await _helper.database;
    final rows = await db.query(T.supplierPayments,
        where: 'supplier_id = ?', whereArgs: [supplierId], orderBy: 'date DESC, id DESC');
    return rows.map(SupplierPayment.fromMap).toList();
  }
}
