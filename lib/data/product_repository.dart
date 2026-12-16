import 'package:sqflite/sqflite.dart' show Transaction;
import '../core/constants.dart';
import '../core/db_helper.dart';
import '../models/product.dart';
import '../models/stock_movement.dart';
import 'stock_movement_repository.dart';
import 'sync_queue_repository.dart';

/// One line of a stock entry: "20 × Roll-on at cost 1.50".
class StockEntryLine {
  final int productId;
  final int qty; // always in single items (9 cases of 12 = 108)
  final int costPrice; // cents per single item
  final int? packCost; // cents per whole pack, when it was bought by the pack
  const StockEntryLine(this.productId, this.qty, this.costPrice, {this.packCost});
}

class ProductRepository {
  ProductRepository([DbHelper? helper]) : _helper = helper ?? DbHelper.instance;
  final DbHelper _helper;

  Future<List<Product>> getAll({String? search, String? category}) async {
    final db = await _helper.database;
    final where = <String>[];
    final args = <Object?>[];
    if (search != null && search.trim().isNotEmpty) {
      where.add('(name LIKE ? OR barcode LIKE ? OR size_or_variant LIKE ?)');
      final q = '%${search.trim()}%';
      args.addAll([q, q, q]);
    }
    if (category != null && category.isNotEmpty) {
      where.add('category = ?');
      args.add(category);
    }
    final rows = await db.query(T.products,
        where: where.isEmpty ? null : where.join(' AND '),
        whereArgs: args,
        orderBy: 'name COLLATE NOCASE');
    return rows.map(Product.fromMap).toList();
  }

  Future<Product?> getById(int id) async {
    final db = await _helper.database;
    final rows = await db.query(T.products, where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Product.fromMap(rows.first);
  }

  /// Remember that these products have been sent to Fiscal. This is not a change
  /// to the product itself, so it is not queued for the accounting sync.
  Future<void> markFiscalSynced(Iterable<int> ids, {DateTime? when}) async {
    final db = await _helper.database;
    final stamp = (when ?? DateTime.now()).toIso8601String();
    await db.transaction((txn) async {
      for (final id in ids) {
        await txn.update(T.products, {'fiscal_synced_at': stamp}, where: 'id = ?', whereArgs: [id]);
      }
    });
  }

  Future<List<Product>> lowStock() async {
    final db = await _helper.database;
    final rows = await db.query(T.products,
        where: 'quantity_in_stock <= low_stock_level', orderBy: 'quantity_in_stock ASC');
    return rows.map(Product.fromMap).toList();
  }

  /// Creates a product. If it starts with stock, a restock movement is recorded.
  Future<int> insert(Product p) async {
    final db = await _helper.database;
    return db.transaction((txn) async {
      final id = await txn.insert(T.products, p.toMap());
      await SyncQueueRepository.enqueue(txn,
          entityType: T.products,
          entityId: id,
          action: SyncAction.create,
          payload: {...p.toMap(), 'id': id});
      if (p.quantityInStock > 0) {
        await StockMovementRepository.insertInTxn(
          txn,
          StockMovement(
            productId: id,
            type: MovementType.restock,
            quantity: p.quantityInStock,
            costPrice: p.costPrice,
            date: DateTime.now(),
            note: 'Opening stock',
          ),
        );
      }
      return id;
    });
  }

  /// Edits details. Stock changes must go through [restock] / [adjust].
  Future<void> update(Product p) async {
    final db = await _helper.database;
    await db.transaction((txn) async {
      final map = p.copyWith(updatedAt: DateTime.now()).toMap()
        ..remove('quantity_in_stock')
        ..remove('fiscal_synced_at') // an edit must not forget that it was sent to Fiscal
        ..['synced'] = 0;
      await txn.update(T.products, map, where: 'id = ?', whereArgs: [p.id]);
      final fresh = await txn.query(T.products, where: 'id = ?', whereArgs: [p.id]);
      await SyncQueueRepository.enqueue(txn,
          entityType: T.products,
          entityId: p.id!,
          action: SyncAction.update,
          payload: fresh.first);
    });
  }

  /// Fails (FK) if the product was already sold; the UI should explain that.
  Future<void> delete(int id) async {
    final db = await _helper.database;
    await db.transaction((txn) async {
      final before = await txn.query(T.products, where: 'id = ?', whereArgs: [id]);
      await txn.delete(T.stockMovements, where: 'product_id = ?', whereArgs: [id]);
      await txn.delete(T.products, where: 'id = ?', whereArgs: [id]);
      await SyncQueueRepository.enqueue(txn,
          entityType: T.products,
          entityId: id,
          action: SyncAction.delete,
          payload: before.isEmpty ? {'id': id} : before.first);
    });
  }

  /// Adds stock and records the cost paid. Also updates the product cost price.
  Future<void> restock(int productId, int qty, int costPrice, {String? note}) async {
    if (qty <= 0) throw ArgumentError('Quantity must be positive');
    final db = await _helper.database;
    await db.transaction((txn) async {
      await txn.rawUpdate(
        'UPDATE ${T.products} SET quantity_in_stock = quantity_in_stock + ?, '
        'cost_price = ?, updated_at = ?, synced = 0 WHERE id = ?',
        [qty, costPrice, DateTime.now().toIso8601String(), productId],
      );
      await StockMovementRepository.insertInTxn(
        txn,
        StockMovement(
          productId: productId,
          type: MovementType.restock,
          quantity: qty,
          costPrice: costPrice,
          date: DateTime.now(),
          note: note,
        ),
      );
      await _enqueueProduct(txn, productId);
    });
  }

  /// Removes stock for a reason (damaged, gift, lost). [qty] is the amount removed.
  Future<void> adjust(int productId, int qty, String reason) async {
    if (qty == 0) throw ArgumentError('Quantity cannot be zero');
    final db = await _helper.database;
    await db.transaction((txn) async {
      await txn.rawUpdate(
        'UPDATE ${T.products} SET quantity_in_stock = MAX(0, quantity_in_stock - ?), '
        'updated_at = ?, synced = 0 WHERE id = ?',
        [qty, DateTime.now().toIso8601String(), productId],
      );
      await StockMovementRepository.insertInTxn(
        txn,
        StockMovement(
          productId: productId,
          type: MovementType.adjustment,
          quantity: -qty,
          date: DateTime.now(),
          note: reason,
        ),
      );
      await _enqueueProduct(txn, productId);
    });
  }

  /// Stock entry: receive many product lines at once (one transaction).
  /// Each line adds quantity, records the cost paid and a restock movement.
  /// [alsoInTxn] runs inside the same transaction (used to record what you owe the supplier together with the stock).
  Future<void> receiveStock(List<StockEntryLine> lines,
      {String? note, Future<void> Function(Transaction txn)? alsoInTxn}) async {
    if (lines.isEmpty) throw ArgumentError('Add at least one product');
    final db = await _helper.database;
    await db.transaction((txn) async {
      final now = DateTime.now();
      for (final l in lines) {
        if (l.qty <= 0) throw ArgumentError('Quantity must be more than zero');
        await txn.rawUpdate(
          'UPDATE ${T.products} SET quantity_in_stock = quantity_in_stock + ?, '
          'cost_price = ?, updated_at = ?, synced = 0 WHERE id = ?',
          [l.qty, l.costPrice, now.toIso8601String(), l.productId],
        );
        if (l.packCost != null) {
          // bought by the pack: remember what one whole pack cost
          await txn.rawUpdate('UPDATE ${T.products} SET pack_cost = ? WHERE id = ?', [l.packCost, l.productId]);
        }
        await StockMovementRepository.insertInTxn(
          txn,
          StockMovement(
            productId: l.productId,
            type: MovementType.restock,
            quantity: l.qty,
            costPrice: l.costPrice,
            date: now,
            note: note,
          ),
        );
        await _enqueueProduct(txn, l.productId);
      }
      if (alsoInTxn != null) await alsoInTxn(txn);
    });
  }

  /// Stock take: set each counted product to its physical count. Only products
  /// whose count differs get an adjustment movement. Returns how many changed.
  Future<int> applyStockTake(Map<int, int> counted, {String? note}) async {
    final db = await _helper.database;
    return db.transaction((txn) async {
      var changed = 0;
      final now = DateTime.now();
      for (final e in counted.entries) {
        final rows = await txn.query(T.products,
            columns: ['quantity_in_stock'], where: 'id = ?', whereArgs: [e.key]);
        if (rows.isEmpty) continue;
        final current = rows.first['quantity_in_stock'] as int;
        final delta = e.value - current;
        if (delta == 0) continue;
        await txn.rawUpdate(
          'UPDATE ${T.products} SET quantity_in_stock = ?, updated_at = ?, synced = 0 '
          'WHERE id = ?',
          [e.value, now.toIso8601String(), e.key],
        );
        await StockMovementRepository.insertInTxn(
          txn,
          StockMovement(
            productId: e.key,
            type: MovementType.adjustment,
            quantity: delta,
            date: now,
            note: note ?? 'Stock take',
          ),
        );
        await _enqueueProduct(txn, e.key);
        changed++;
      }
      return changed;
    });
  }

  Future<void> _enqueueProduct(dynamic txn, int productId) async {
    final fresh = await txn.query(T.products, where: 'id = ?', whereArgs: [productId]);
    await SyncQueueRepository.enqueue(txn,
        entityType: T.products,
        entityId: productId,
        action: SyncAction.update,
        payload: fresh.first);
  }
}
