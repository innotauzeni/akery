import 'package:sqflite/sqflite.dart';

import '../core/calc.dart';
import '../core/constants.dart';
import '../core/db_helper.dart';
import '../models/payment.dart';
import '../models/sale.dart';
import '../models/sale_item.dart';
import '../models/stock_movement.dart';
import 'stock_movement_repository.dart';
import 'sync_queue_repository.dart';

class InsufficientStockException implements Exception {
  final int productId;
  final String productName;
  final int available;
  final int requested;
  InsufficientStockException(this.productId, this.productName, this.available, this.requested);
  @override
  String toString() =>
      'Not enough stock for $productName (have $available, need $requested)';
}

class DayStat {
  final String day; // yyyy-MM-dd
  final int count;
  final int total;
  final int profit;
  const DayStat(this.day, this.count, this.total, this.profit);
}

class SaleRepository {
  SaleRepository([DbHelper? helper]) : _helper = helper ?? DbHelper.instance;
  final DbHelper _helper;

  /// Saves sale + items + stock reduction + stock movements + sync rows in ONE
  /// transaction. Throws [InsufficientStockException] unless [allowOversell].
  Future<int> createSale(
    Sale sale,
    List<SaleItem> items, {
    bool allowOversell = false,
    String paymentMethod = 'cash',
  }) async {
    if (items.isEmpty) throw ArgumentError('A sale needs at least one item');
    final balance = sale.balanceDue;
    if (balance > 0 && sale.customerId == null) {
      throw ArgumentError('A customer is required when a balance is due');
    }
    final db = await _helper.database;
    return db.transaction((txn) async {
      // 1. stock check
      for (final it in items) {
        final row = await txn.query(T.products,
            columns: ['name', 'quantity_in_stock'],
            where: 'id = ?',
            whereArgs: [it.productId]);
        if (row.isEmpty) throw ArgumentError('Product ${it.productId} not found');
        final have = row.first['quantity_in_stock'] as int;
        if (!allowOversell && have < it.quantity) {
          throw InsufficientStockException(
              it.productId, row.first['name'] as String, have, it.quantity);
        }
      }
      // 2. sale row
      final saleId = await txn.insert(T.sales, sale.toMap());
      // 3. items + stock + movements
      for (final it in items) {
        await txn.insert(T.saleItems, {...it.toMap(), 'sale_id': saleId});
        await txn.rawUpdate(
          'UPDATE ${T.products} SET quantity_in_stock = MAX(0, quantity_in_stock - ?), '
          'updated_at = ?, synced = 0 WHERE id = ?',
          [it.quantity, DateTime.now().toIso8601String(), it.productId],
        );
        await StockMovementRepository.insertInTxn(
          txn,
          StockMovement(
            productId: it.productId,
            type: MovementType.sale,
            quantity: -it.quantity,
            costPrice: it.unitCost,
            date: sale.date,
            note: 'Sale #$saleId',
          ),
        );
      }
      // 3b. money received at the till is recorded as a payment too
      if (sale.amountPaid > 0) {
        final payment = Payment(
          saleId: saleId,
          customerId: sale.customerId,
          amount: sale.amountPaid,
          date: sale.date,
          method: paymentMethod,
        );
        final payId = await txn.insert(T.payments, payment.toMap());
        await SyncQueueRepository.enqueue(txn,
            entityType: T.payments,
            entityId: payId,
            action: SyncAction.create,
            payload: {...payment.toMap(), 'id': payId});
      }
      // 4. sync row for the sale (items embedded)
      await SyncQueueRepository.enqueue(txn,
          entityType: T.sales,
          entityId: saleId,
          action: SyncAction.create,
          payload: {
            ...sale.toMap(),
            'id': saleId,
            'items': items.map((i) => {...i.toMap(), 'sale_id': saleId}).toList(),
          });
      return saleId;
    });
  }

  /// A balance brought forward (from an imported customer list). Counts as money
  /// the customer owes, but NOT as a sale: no stock, no profit, not in sales totals.
  Future<int> createOpeningBalance({
    required int customerId,
    required int amount,
    required DateTime dueDate,
  }) async {
    if (amount <= 0) throw ArgumentError('Balance must be more than zero');
    final sale = Sale(
      customerId: customerId,
      date: DateTime.now(),
      totalAmount: amount,
      amountPaid: 0,
      balanceDue: amount,
      paymentType: PaymentType.credit,
      dueDate: dueDate,
      status: Calc.status(balanceDue: amount, dueDate: dueDate),
      kind: 'opening',
    );
    final db = await _helper.database;
    return db.transaction((txn) async {
      final id = await txn.insert(T.sales, sale.toMap());
      await SyncQueueRepository.enqueue(txn,
          entityType: T.sales,
          entityId: id,
          action: SyncAction.create,
          payload: {...sale.toMap(), 'id': id, 'items': <Object>[]});
      return id;
    });
  }

  Future<Sale?> getById(int id) async {
    final db = await _helper.database;
    final rows = await db.query(T.sales, where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Sale.fromMap(rows.first);
  }

  Future<List<SaleItem>> itemsFor(int saleId) async {
    final db = await _helper.database;
    final rows = await db.query(T.saleItems, where: 'sale_id = ?', whereArgs: [saleId]);
    return rows.map(SaleItem.fromMap).toList();
  }

  Future<List<Sale>> between(DateTime from, DateTime to) async {
    final db = await _helper.database;
    final rows = await db.query(T.sales,
        where: "date >= ? AND date < ? AND kind = 'sale'",
        whereArgs: [from.toIso8601String(), to.toIso8601String()],
        orderBy: 'date DESC');
    return rows.map(Sale.fromMap).toList();
  }

  Future<List<Sale>> recent({int limit = 100}) async {
    final db = await _helper.database;
    final rows = await db.query(T.sales, orderBy: 'date DESC', limit: limit);
    return rows.map(Sale.fromMap).toList();
  }

  Future<List<Sale>> forCustomer(int customerId) async {
    final db = await _helper.database;
    final rows = await db.query(T.sales,
        where: 'customer_id = ?', whereArgs: [customerId], orderBy: 'date DESC');
    return rows.map(Sale.fromMap).toList();
  }

  /// Sales that still have a balance (owing + overdue), oldest due date first.
  Future<List<Sale>> outstanding() async {
    final db = await _helper.database;
    final rows = await db.query(T.sales,
        where: 'balance_due > 0', orderBy: 'due_date ASC');
    return rows.map(Sale.fromMap).toList();
  }

  /// Number of different customers with an overdue balance.
  Future<int> overdueCustomerCount() async {
    await refreshOverdue();
    final db = await _helper.database;
    final r = await db.rawQuery(
        "SELECT COUNT(DISTINCT customer_id) AS c FROM ${T.sales} WHERE status = 'overdue' AND balance_due > 0");
    return (r.first['c'] as int?) ?? 0;
  }

  Future<List<Sale>> overdue() async {
    await refreshOverdue();
    final db = await _helper.database;
    final rows = await db.query(T.sales,
        where: "status = 'overdue'", orderBy: 'due_date ASC');
    return rows.map(Sale.fromMap).toList();
  }

  /// Marks sales overdue when due_date has passed and balance > 0.
  /// Returns how many changed. Call on app start / dashboard load / daily job.
  Future<int> refreshOverdue({DateTime? now}) async {
    final db = await _helper.database;
    final n = now ?? DateTime.now();
    final startOfToday = DateTime(n.year, n.month, n.day).toIso8601String();
    return db.transaction((txn) async {
      final rows = await txn.query(
        T.sales,
        where: "balance_due > 0 AND due_date IS NOT NULL AND due_date < ? "
            "AND status != 'overdue'",
        whereArgs: [startOfToday],
      );
      for (final r in rows) {
        final id = r['id'] as int;
        await txn.update(T.sales, {'status': 'overdue', 'synced': 0},
            where: 'id = ?', whereArgs: [id]);
        await SyncQueueRepository.enqueue(txn,
            entityType: T.sales,
            entityId: id,
            action: SyncAction.update,
            payload: {...r, 'status': 'overdue'});
      }
      return rows.length;
    });
  }

  /// Changes a saved sale: quantities, prices, items, customer or due date, all in one
  /// transaction. Stock is adjusted by the difference only. Money already paid stays on the
  /// sale; if the new total is lower than what was paid, the newest payments are reduced and
  /// the amount to give back to the customer is returned.
  Future<int> updateSale(
    int saleId, {
    required List<SaleItem> items,
    int? customerId,
    DateTime? dueDate,
    bool allowOversell = false,
  }) async {
    if (items.isEmpty) throw ArgumentError('A sale needs at least one item. Cancel the sale instead.');
    if (items.any((i) => i.quantity <= 0 || i.unitPrice < 0)) {
      throw ArgumentError('Check the quantities and prices');
    }
    final db = await _helper.database;
    return db.transaction((txn) async {
      final saleRows = await txn.query(T.sales, where: 'id = ?', whereArgs: [saleId]);
      if (saleRows.isEmpty) throw ArgumentError('This sale no longer exists');
      final old = Sale.fromMap(saleRows.first);
      if (old.isOpening) throw ArgumentError('An opening balance has no items to edit');
      final oldItems =
          (await txn.query(T.saleItems, where: 'sale_id = ?', whereArgs: [saleId])).map(SaleItem.fromMap).toList();

      final oldQty = <int, int>{};
      final oldCost = <int, int>{};
      for (final it in oldItems) {
        oldQty[it.productId] = (oldQty[it.productId] ?? 0) + it.quantity;
        oldCost[it.productId] = it.unitCost;
      }
      final newQty = <int, int>{};
      for (final it in items) {
        newQty[it.productId] = (newQty[it.productId] ?? 0) + it.quantity;
      }

      // items keep the cost they had when first sold, so past profit does not move
      final lines = <SaleItem>[];
      for (final it in items) {
        var cost = oldCost[it.productId];
        if (cost == null) {
          final row = await txn.query(T.products, columns: ['cost_price'], where: 'id = ?', whereArgs: [it.productId]);
          if (row.isEmpty) throw ArgumentError('Product ${it.productId} not found');
          cost = row.first['cost_price'] as int;
        }
        lines.add(SaleItem(
            saleId: saleId, productId: it.productId, quantity: it.quantity, unitPrice: it.unitPrice, unitCost: cost));
      }

      final total = Calc.saleTotal(lines);
      final excess = old.amountPaid > total ? old.amountPaid - total : 0;
      final paid = old.amountPaid - excess;
      final balance = total - paid;
      if (balance > 0 && customerId == null) {
        throw ArgumentError('A customer is required when a balance is due');
      }

      // stock: only the difference moves
      for (final pid in {...oldQty.keys, ...newQty.keys}) {
        final diff = (newQty[pid] ?? 0) - (oldQty[pid] ?? 0);
        if (diff == 0) continue;
        final row =
            await txn.query(T.products, columns: ['name', 'quantity_in_stock'], where: 'id = ?', whereArgs: [pid]);
        final have = row.first['quantity_in_stock'] as int;
        if (diff > 0 && !allowOversell && have < diff) {
          throw InsufficientStockException(pid, row.first['name'] as String, have, diff);
        }
        await txn.rawUpdate(
          'UPDATE ${T.products} SET quantity_in_stock = MAX(0, quantity_in_stock - ?), '
          'updated_at = ?, synced = 0 WHERE id = ?',
          [diff, DateTime.now().toIso8601String(), pid],
        );
        await StockMovementRepository.insertInTxn(
          txn,
          StockMovement(
            productId: pid,
            type: diff > 0 ? MovementType.sale : MovementType.returned,
            quantity: -diff,
            costPrice: oldCost[pid] ?? lines.firstWhere((l) => l.productId == pid).unitCost,
            date: DateTime.now(),
            note: 'Sale #$saleId edited',
          ),
        );
      }

      // money: take back anything paid above the new total, newest payment first
      var left = excess;
      final payments = await txn.query(T.payments, where: 'sale_id = ?', whereArgs: [saleId], orderBy: 'date DESC, id DESC');
      for (final r in payments) {
        final p = Payment.fromMap(r);
        final cut = left < p.amount ? left : p.amount;
        left -= cut;
        if (cut == p.amount && cut > 0) {
          await txn.delete(T.payments, where: 'id = ?', whereArgs: [p.id]);
          await SyncQueueRepository.enqueue(txn,
              entityType: T.payments, entityId: p.id!, action: SyncAction.delete, payload: {'id': p.id});
        } else if (cut > 0 || customerId != old.customerId) {
          final changed = {...r, 'amount': p.amount - cut, 'customer_id': customerId, 'synced': 0};
          await txn.update(T.payments, changed, where: 'id = ?', whereArgs: [p.id]);
          await SyncQueueRepository.enqueue(txn,
              entityType: T.payments, entityId: p.id!, action: SyncAction.update, payload: changed);
        }
      }

      await txn.delete(T.saleItems, where: 'sale_id = ?', whereArgs: [saleId]);
      for (final l in lines) {
        await txn.insert(T.saleItems, l.toMap());
      }

      final due = balance > 0 ? (dueDate ?? old.dueDate) : null;
      final updated = Sale(
        id: saleId,
        customerId: customerId,
        date: old.date,
        totalAmount: total,
        amountPaid: paid,
        balanceDue: balance,
        paymentType: Calc.paymentType(total, paid),
        dueDate: due,
        status: Calc.status(balanceDue: balance, dueDate: due),
        kind: old.kind,
      );
      await txn.update(T.sales, updated.toMap(), where: 'id = ?', whereArgs: [saleId]);
      await SyncQueueRepository.enqueue(txn,
          entityType: T.sales,
          entityId: saleId,
          action: SyncAction.update,
          payload: {...updated.toMap(), 'items': lines.map((l) => l.toMap()).toList()});
      return excess;
    });
  }

  /// Cancels a sale: puts stock back (as 'return') and removes the sale.
  Future<void> delete(int saleId) async {
    final db = await _helper.database;
    await db.transaction((txn) async {
      final items = await txn.query(T.saleItems, where: 'sale_id = ?', whereArgs: [saleId]);
      for (final r in items) {
        final it = SaleItem.fromMap(r);
        await txn.rawUpdate(
          'UPDATE ${T.products} SET quantity_in_stock = quantity_in_stock + ?, synced = 0 '
          'WHERE id = ?',
          [it.quantity, it.productId],
        );
        await StockMovementRepository.insertInTxn(
          txn,
          StockMovement(
            productId: it.productId,
            type: MovementType.returned,
            quantity: it.quantity,
            costPrice: it.unitCost,
            date: DateTime.now(),
            note: 'Sale #$saleId cancelled',
          ),
        );
      }
      // reminders already sent stay in the log, just no longer tied to this sale
      await txn.update(T.remindersLog, {'sale_id': null}, where: 'sale_id = ?', whereArgs: [saleId]);
      for (final p in await txn.query(T.payments, columns: ['id'], where: 'sale_id = ?', whereArgs: [saleId])) {
        await SyncQueueRepository.enqueue(txn,
            entityType: T.payments, entityId: p['id'] as int, action: SyncAction.delete, payload: {'id': p['id']});
      }
      await txn.delete(T.payments, where: 'sale_id = ?', whereArgs: [saleId]);
      await txn.delete(T.saleItems, where: 'sale_id = ?', whereArgs: [saleId]);
      await txn.delete(T.sales, where: 'id = ?', whereArgs: [saleId]);
      await SyncQueueRepository.enqueue(txn,
          entityType: T.sales,
          entityId: saleId,
          action: SyncAction.delete,
          payload: {'id': saleId});
    });
  }

  // ---- aggregates (used by dashboard / reports) ----

  /// Gross profit = sum((unit_price - unit_cost) * qty) for sales in range.
  Future<int> grossProfit(DateTime from, DateTime to) async {
    final db = await _helper.database;
    final r = await db.rawQuery('''
      SELECT COALESCE(SUM((si.unit_price - si.unit_cost) * si.quantity), 0) AS p
      FROM ${T.saleItems} si JOIN ${T.sales} s ON s.id = si.sale_id
      WHERE s.date >= ? AND s.date < ?
    ''', [from.toIso8601String(), to.toIso8601String()]);
    return (r.first['p'] as int?) ?? 0;
  }

  /// Per-day sales count, total and gross profit (for the monthly report).
  Future<List<DayStat>> dailyBreakdown(DateTime from, DateTime to) async {
    final db = await _helper.database;
    final args = [from.toIso8601String(), to.toIso8601String()];
    final a = await db.rawQuery(
        "SELECT substr(date,1,10) AS d, COUNT(*) AS c, SUM(total_amount) AS t "
        "FROM ${T.sales} WHERE date >= ? AND date < ? AND kind = 'sale' GROUP BY d ORDER BY d",
        args);
    final b = await db.rawQuery(
        "SELECT substr(s.date,1,10) AS d, SUM((si.unit_price - si.unit_cost) * si.quantity) AS p "
        "FROM ${T.saleItems} si JOIN ${T.sales} s ON s.id = si.sale_id "
        "WHERE s.date >= ? AND s.date < ? GROUP BY d",
        args);
    final profit = {for (final r in b) r["d"] as String: (r["p"] as int?) ?? 0};
    return [
      for (final r in a)
        DayStat(r["d"] as String, (r["c"] as int?) ?? 0, (r["t"] as int?) ?? 0,
            profit[r["d"]] ?? 0)
    ];
  }

  /// Best sellers in the range, by quantity sold.
  Future<List<TopProduct>> topProducts(DateTime from, DateTime to, {int limit = 5}) async {
    final db = await _helper.database;
    final rows = await db.rawQuery(
        "SELECT p.name AS name, p.size_or_variant AS variant, SUM(si.quantity) AS q, "
        "SUM(si.quantity * si.unit_price) AS r "
        "FROM ${T.saleItems} si "
        "JOIN ${T.sales} s ON s.id = si.sale_id "
        "JOIN ${T.products} p ON p.id = si.product_id "
        "WHERE s.date >= ? AND s.date < ? "
        "GROUP BY si.product_id ORDER BY q DESC, r DESC LIMIT ?",
        [from.toIso8601String(), to.toIso8601String(), limit]);
    return [
      for (final r in rows)
        TopProduct(
          (r["variant"] == null || (r["variant"] as String).isEmpty)
              ? r["name"] as String
              : "${r["name"]} ${r["variant"]}",
          (r["q"] as int?) ?? 0,
          (r["r"] as int?) ?? 0,
        )
    ];
  }

  /// Quantity, revenue and profit per product for sales in the range (real sales only).
  Future<List<ProductSales>> productSales(DateTime from, DateTime to) async {
    final db = await _helper.database;
    final rows = await db.rawQuery(
        "SELECT si.product_id AS id, SUM(si.quantity) AS q, SUM(si.quantity * si.unit_price) AS r, "
        "SUM((si.unit_price - si.unit_cost) * si.quantity) AS p "
        "FROM ${T.saleItems} si JOIN ${T.sales} s ON s.id = si.sale_id "
        "WHERE s.date >= ? AND s.date < ? AND s.kind = 'sale' GROUP BY si.product_id",
        [from.toIso8601String(), to.toIso8601String()]);
    return [
      for (final r in rows)
        ProductSales(r['id'] as int, (r['q'] as int?) ?? 0, (r['r'] as int?) ?? 0, (r['p'] as int?) ?? 0)
    ];
  }

  /// Balance still unpaid on sales made in the range.
  Future<int> creditOutstanding(DateTime from, DateTime to) async {
    final db = await _helper.database;
    return _sum(db, T.sales, 'balance_due', from, to);
  }

  Future<int> salesTotal(DateTime from, DateTime to) async {
    final db = await _helper.database;
    return _sum(db, T.sales, 'total_amount', from, to);
  }

  static Future<int> _sum(
      DatabaseExecutor db, String table, String col, DateTime from, DateTime to) async {
    final r = await db.rawQuery(
        "SELECT COALESCE(SUM($col),0) AS v FROM $table WHERE date >= ? AND date < ? AND kind = 'sale'",
        [from.toIso8601String(), to.toIso8601String()]);
    return (r.first['v'] as int?) ?? 0;
  }

  /// Re-derives status for one sale (used after payments).
  static SaleStatus statusFor(int balance, DateTime? due) =>
      Calc.status(balanceDue: balance, dueDate: due);
}

class ProductSales {
  final int productId;
  final int quantity;
  final int revenue; // cents
  final int profit; // cents
  const ProductSales(this.productId, this.quantity, this.revenue, this.profit);
}

class TopProduct {
  final String name;
  final int quantity;
  final int revenue; // cents
  const TopProduct(this.name, this.quantity, this.revenue);
}
