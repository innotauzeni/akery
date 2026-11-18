import 'package:sqflite/sqflite.dart';

import '../core/calc.dart';
import '../core/constants.dart';
import '../core/db_helper.dart';
import '../models/payment.dart';
import '../models/sale.dart';
import 'sync_queue_repository.dart';

class PaymentRepository {
  PaymentRepository([DbHelper? helper]) : _helper = helper ?? DbHelper.instance;
  final DbHelper _helper;

  /// Records a payment against ONE sale. Updates amount_paid, balance_due and
  /// status in the same transaction. Paying more than the balance is rejected.
  Future<int> addPayment(Payment p) async {
    final db = await _helper.database;
    return db.transaction((txn) => _apply(txn, p));
  }

  /// Customer pays a lump sum: it is spread over their unpaid sales, oldest
  /// due date first, creating one payment per sale. One transaction.
  Future<void> payCustomer(int customerId, int amount, String method) async {
    if (amount <= 0) throw ArgumentError('Payment must be more than zero');
    final db = await _helper.database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        T.sales,
        where: 'customer_id = ? AND balance_due > 0',
        whereArgs: [customerId],
        orderBy: 'CASE WHEN due_date IS NULL THEN 1 ELSE 0 END, due_date ASC, date ASC',
      );
      final sales = rows.map(Sale.fromMap).toList();
      final owing = sales.fold<int>(0, (s, e) => s + e.balanceDue);
      if (amount > owing) throw ArgumentError('Payment is more than the total owing');
      final parts = Calc.allocate([for (final s in sales) s.balanceDue], amount);
      final now = DateTime.now();
      for (var i = 0; i < sales.length; i++) {
        if (parts[i] <= 0) continue;
        await _apply(
          txn,
          Payment(
              saleId: sales[i].id!,
              customerId: customerId,
              amount: parts[i],
              date: now,
              method: method),
        );
      }
    });
  }

  static Future<int> _apply(DatabaseExecutor txn, Payment p) async {
    if (p.amount <= 0) throw ArgumentError('Payment must be more than zero');
    final rows = await txn.query(T.sales, where: 'id = ?', whereArgs: [p.saleId]);
    if (rows.isEmpty) throw ArgumentError('Sale not found');
    final sale = Sale.fromMap(rows.first);
    if (p.amount > sale.balanceDue) {
      throw ArgumentError('Payment is more than the balance owing');
    }
    final paid = sale.amountPaid + p.amount;
    final balance = Calc.balance(sale.totalAmount, paid);
    final status = Calc.status(balanceDue: balance, dueDate: sale.dueDate);

    final id = await txn.insert(T.payments, p.toMap());
    await txn.update(
      T.sales,
      {
        'amount_paid': paid,
        'balance_due': balance,
        'status': status.name,
        'synced': 0,
      },
      where: 'id = ?',
      whereArgs: [p.saleId],
    );
    await SyncQueueRepository.enqueue(txn,
        entityType: T.payments,
        entityId: id,
        action: SyncAction.create,
        payload: {...p.toMap(), 'id': id});
    await SyncQueueRepository.enqueue(txn,
        entityType: T.sales,
        entityId: p.saleId,
        action: SyncAction.update,
        payload: {
          ...sale.toMap(),
          'amount_paid': paid,
          'balance_due': balance,
          'status': status.name,
        });
    return id;
  }

  Future<List<Payment>> forSale(int saleId) async {
    final db = await _helper.database;
    final rows = await db.query(T.payments,
        where: 'sale_id = ?', whereArgs: [saleId], orderBy: 'date DESC, id DESC');
    return rows.map(Payment.fromMap).toList();
  }

  Future<List<Payment>> forCustomer(int customerId) async {
    final db = await _helper.database;
    final rows = await db.query(T.payments,
        where: 'customer_id = ?', whereArgs: [customerId], orderBy: 'date DESC, id DESC');
    return rows.map(Payment.fromMap).toList();
  }

  Future<int> totalBetween(DateTime from, DateTime to) async {
    final db = await _helper.database;
    final r = await db.rawQuery(
        'SELECT COALESCE(SUM(amount),0) AS v FROM ${T.payments} WHERE date >= ? AND date < ?',
        [from.toIso8601String(), to.toIso8601String()]);
    return (r.first['v'] as int?) ?? 0;
  }
}
