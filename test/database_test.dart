import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shop_tracker/core/constants.dart';
import 'package:shop_tracker/core/db_helper.dart';
import 'package:shop_tracker/data/customer_repository.dart';
import 'package:shop_tracker/data/payment_repository.dart';
import 'package:shop_tracker/data/product_repository.dart';
import 'package:shop_tracker/data/sale_repository.dart';
import 'package:shop_tracker/data/stock_movement_repository.dart';
import 'package:shop_tracker/data/sync_queue_repository.dart';
import 'package:shop_tracker/models/customer.dart';
import 'package:shop_tracker/models/payment.dart';
import 'package:shop_tracker/models/product.dart';
import 'package:shop_tracker/models/sale.dart';
import 'package:shop_tracker/models/sale_item.dart';
import 'package:shop_tracker/services/backup_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory dir;
  late DbHelper helper;
  late ProductRepository products;
  late CustomerRepository customers;
  late SaleRepository sales;
  late PaymentRepository payments;
  late SyncQueueRepository queue;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('akery_test_');
    helper = DbHelper.forPath(p.join(dir.path, 'test.db'));
    products = ProductRepository(helper);
    customers = CustomerRepository(helper);
    sales = SaleRepository(helper);
    payments = PaymentRepository(helper);
    queue = SyncQueueRepository(helper);
    await helper.database; // creates + migrates
  });

  tearDown(() async {
    await helper.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  Future<int> addProduct({int cost = 300, int price = 500, int qty = 10}) {
    final now = DateTime.now();
    return products.insert(Product(
      name: 'Roll-on',
      category: 'Roll-on',
      costPrice: cost,
      sellingPrice: price,
      quantityInStock: qty,
      createdAt: now,
      updatedAt: now,
    ));
  }

  Future<int> addCustomer() => customers.insert(Customer(name: 'Tendai', createdAt: DateTime.now()));

  Sale cashSale(int total, {int? customerId}) => Sale(
        customerId: customerId,
        date: DateTime.now(),
        totalAmount: total,
        amountPaid: total,
        balanceDue: 0,
        paymentType: PaymentType.cash,
        status: SaleStatus.paid,
      );

  Sale creditSale(int total, int paid, int customerId, DateTime due) => Sale(
        customerId: customerId,
        date: DateTime.now(),
        totalAmount: total,
        amountPaid: paid,
        balanceDue: total - paid,
        paymentType: paid == 0 ? PaymentType.credit : PaymentType.partial,
        dueDate: due,
        status: SaleStatus.owing,
      );

  SaleItem item(int productId, int qty) =>
      SaleItem(productId: productId, quantity: qty, unitPrice: 500, unitCost: 300);

  Future<Map<String, Object?>> saleRow(int id) async =>
      (await (await helper.database).query(T.sales, where: 'id = ?', whereArgs: [id])).single;

  group('sales', () {
    test('a cash sale reduces stock and writes items, payment, movement and sync rows', () async {
      final pid = await addProduct(qty: 10);
      final id = await sales.createSale(cashSale(1500), [item(pid, 3)]);

      expect((await products.getById(pid))!.quantityInStock, 7);
      expect(await sales.itemsFor(id), hasLength(1));
      expect(await payments.forSale(id), hasLength(1));
      expect((await payments.forSale(id)).single.amount, 1500);

      final moves = await StockMovementRepository(helper).forProduct(pid);
      expect(moves.map((m) => m.type), containsAll([MovementType.restock, MovementType.sale]));
      expect(moves.firstWhere((m) => m.type == MovementType.sale).quantity, -3);

      final types = (await queue.pending()).map((e) => e.entityType).toSet();
      expect(types, containsAll(['products', 'sales', 'payments', 'stock_movements']));
      expect(await sales.grossProfit(DateTime(2000), DateTime(2100)), 600); // (500-300)*3
    });

    test('selling more than is in stock fails and writes NOTHING (rollback)', () async {
      final pid = await addProduct(qty: 2);
      final before = await queue.count();
      await expectLater(
          sales.createSale(cashSale(2500), [item(pid, 5)]),
          throwsA(isA<InsufficientStockException>()));
      expect(await sales.recent(), isEmpty);
      expect((await products.getById(pid))!.quantityInStock, 2);
      expect(await queue.count(), before);
    });

    test('override allows selling beyond stock (stock never goes negative)', () async {
      final pid = await addProduct(qty: 2);
      await sales.createSale(cashSale(2500), [item(pid, 5)], allowOversell: true);
      expect((await products.getById(pid))!.quantityInStock, 0);
    });

    test('a balance owing requires a customer', () async {
      final pid = await addProduct();
      final sale = Sale(
          date: DateTime.now(),
          totalAmount: 500,
          amountPaid: 0,
          balanceDue: 500,
          paymentType: PaymentType.credit,
          status: SaleStatus.owing);
      await expectLater(sales.createSale(sale, [item(pid, 1)]), throwsArgumentError);
    });

    test('profit uses the cost copied at sale time, even if the price changes later', () async {
      final pid = await addProduct(cost: 300, price: 500);
      await sales.createSale(cashSale(500), [item(pid, 1)]);
      await products.restock(pid, 5, 450); // cost goes up afterwards
      expect(await sales.grossProfit(DateTime(2000), DateTime(2100)), 200);
    });
  });

  group('payments and credit', () {
    test('partial payments reduce the balance and settle the sale', () async {
      final pid = await addProduct();
      final cid = await addCustomer();
      final id = await sales.createSale(
          creditSale(1500, 0, cid, DateTime.now().add(const Duration(days: 14))), [item(pid, 3)]);

      await payments.addPayment(Payment(saleId: id, customerId: cid, amount: 500, date: DateTime.now()));
      var row = await saleRow(id);
      expect(row['amount_paid'], 500);
      expect(row['balance_due'], 1000);
      expect(row['status'], 'owing');

      await payments.addPayment(Payment(saleId: id, customerId: cid, amount: 1000, date: DateTime.now()));
      row = await saleRow(id);
      expect(row['balance_due'], 0);
      expect(row['status'], 'paid');
    });

    test('paying more than the balance is rejected', () async {
      final pid = await addProduct();
      final cid = await addCustomer();
      final id = await sales.createSale(
          creditSale(500, 0, cid, DateTime.now().add(const Duration(days: 7))), [item(pid, 1)]);
      await expectLater(
          payments.addPayment(Payment(saleId: id, customerId: cid, amount: 501, date: DateTime.now())),
          throwsArgumentError);
      expect((await saleRow(id))['balance_due'], 500);
    });

    test('a lump payment settles the oldest due date first', () async {
      final pid = await addProduct(qty: 20);
      final cid = await addCustomer();
      final later = await sales.createSale(
          creditSale(2000, 0, cid, DateTime.now().add(const Duration(days: 20))), [item(pid, 4)]);
      final sooner = await sales.createSale(
          creditSale(1000, 0, cid, DateTime.now().add(const Duration(days: 5))), [item(pid, 2)]);

      await payments.payCustomer(cid, 1500, 'cash');

      expect((await saleRow(sooner))['balance_due'], 0); // paid in full first
      expect((await saleRow(later))['balance_due'], 1500); // 500 of it paid
      await expectLater(payments.payCustomer(cid, 99999, 'cash'), throwsArgumentError);
    });

    test('sales past their due date become overdue; paid ones do not', () async {
      final pid = await addProduct(qty: 20);
      final cid = await addCustomer();
      final past = DateTime.now().subtract(const Duration(days: 3));
      final overdue = await sales.createSale(creditSale(500, 0, cid, past), [item(pid, 1)]);
      final future = await sales.createSale(
          creditSale(500, 0, cid, DateTime.now().add(const Duration(days: 3))), [item(pid, 1)]);
      final paid = await sales.createSale(creditSale(500, 0, cid, past), [item(pid, 1)]);
      await payments.addPayment(Payment(saleId: paid, customerId: cid, amount: 500, date: DateTime.now()));

      expect(await sales.refreshOverdue(), greaterThanOrEqualTo(1));
      expect((await saleRow(overdue))['status'], 'overdue');
      expect((await saleRow(future))['status'], 'owing');
      expect((await saleRow(paid))['status'], 'paid');

      final b = (await customers.withBalances()).single;
      expect(b.totalOwing, 1000);
      expect(b.overdue, 500);
      expect(await sales.overdueCustomerCount(), 1);
    });
  });

  group('dashboard data', () {
    test('best sellers are ranked by quantity and a day bar total is correct', () async {
      final a = await addProduct(qty: 50);
      final now = DateTime.now();
      final b = await products.insert(Product(
          name: 'Perfume',
          category: 'Perfume',
          sizeOrVariant: '50ml',
          costPrice: 1000,
          sellingPrice: 2500,
          quantityInStock: 50,
          createdAt: now,
          updatedAt: now));
      await sales.createSale(cashSale(2500), [item(a, 5)]); // 5 roll-ons
      await sales.createSale(
          cashSale(5000),
          [SaleItem(productId: b, quantity: 2, unitPrice: 2500, unitCost: 1000)]);
      final top = await sales.topProducts(DateTime(2000), DateTime(2100));
      expect(top.first.name, 'Roll-on');
      expect(top.first.quantity, 5);
      expect(top.last.name, 'Perfume 50ml');
      expect(top.last.revenue, 5000);
      final days = await sales.dailyBreakdown(DateTime(2000), DateTime(2100));
      expect(days.single.count, 2);
      expect(days.single.total, 7500);
    });
  });

  group('stock', () {
    test('stock entry adds many lines in one go and updates cost', () async {
      final a = await addProduct(qty: 1);
      final b = await addProduct(qty: 0);
      await products.receiveStock([StockEntryLine(a, 20, 350), StockEntryLine(b, 5, 400)], note: 'Supplier X');
      expect((await products.getById(a))!.quantityInStock, 21);
      expect((await products.getById(a))!.costPrice, 350);
      expect((await products.getById(b))!.quantityInStock, 5);
    });

    test('stock take only adjusts products whose count differs', () async {
      final a = await addProduct(qty: 10);
      final b = await addProduct(qty: 6);
      final changed = await products.applyStockTake({a: 8, b: 6});
      expect(changed, 1);
      expect((await products.getById(a))!.quantityInStock, 8);
      final moves = await StockMovementRepository(helper).forProduct(a);
      expect(moves.first.type, MovementType.adjustment);
      expect(moves.first.quantity, -2);
      final bMoves = await StockMovementRepository(helper).forProduct(b);
      expect(bMoves.where((m) => m.type == MovementType.adjustment), isEmpty);
    });

    test('removing stock for a reason never goes below zero', () async {
      final a = await addProduct(qty: 3);
      await products.adjust(a, 10, 'Lost');
      expect((await products.getById(a))!.quantityInStock, 0);
    });
  });

  group('sync queue', () {
    test('success deletes the row and flags the record synced; failure keeps it', () async {
      final pid = await addProduct();
      final items = await queue.pending();
      final productItem = items.firstWhere((i) => i.entityType == 'products');

      await queue.markFailure(productItem, 'No connection');
      var again = (await queue.pending()).firstWhere((i) => i.id == productItem.id);
      expect(again.attempts, 1);
      expect(again.lastError, 'No connection');
      expect(again.lastAttemptAt, isNotNull);

      await queue.markSuccess(again);
      expect((await queue.pending()).where((i) => i.id == productItem.id), isEmpty);
      final row = (await (await helper.database)
              .query(T.products, where: 'id = ?', whereArgs: [pid]))
          .single;
      expect(row['synced'], 1);
    });

    test('every customer / expense style write is queued in the same transaction', () async {
      final before = await queue.count();
      await addCustomer();
      expect(await queue.count(), before + 1);
    });
  });

  group('backup validation', () {
    test('accepts a real app database', () async {
      await helper.close();
      await BackupService(helper: helper).validate(File(await helper.path));
    });

    test('rejects a database that is not from this app', () async {
      final other = p.join(dir.path, 'other.db');
      final db = await databaseFactoryFfi.openDatabase(other,
          options: OpenDatabaseOptions(version: 1, onCreate: (db, _) => db.execute('CREATE TABLE x(a)')));
      await db.close();
      await expectLater(BackupService(helper: helper).validate(File(other)),
          throwsA(isA<BackupException>()));
    });

    test('rejects a backup from a newer app version', () async {
      final newer = p.join(dir.path, 'newer.db');
      final db = await databaseFactoryFfi.openDatabase(newer,
          options: OpenDatabaseOptions(
              version: DbHelper.schemaVersion + 1,
              onCreate: (db, _) async {
                for (final t in BackupService.requiredTables) {
                  await db.execute('CREATE TABLE $t(id INTEGER)');
                }
              }));
      await db.close();
      await expectLater(BackupService(helper: helper).validate(File(newer)),
          throwsA(isA<BackupException>()));
    });

    test('rejects a file that is not a database', () async {
      final junk = File(p.join(dir.path, 'junk.db'))..writeAsStringSync('hello');
      await expectLater(BackupService(helper: helper).validate(junk), throwsA(isA<BackupException>()));
    });
  });
}
