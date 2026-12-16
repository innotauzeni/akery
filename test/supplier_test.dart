import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shop_tracker/core/constants.dart';
import 'package:shop_tracker/core/db_helper.dart';
import 'package:shop_tracker/data/product_repository.dart';
import 'package:shop_tracker/data/supplier_repository.dart';
import 'package:shop_tracker/data/sync_queue_repository.dart';
import 'package:shop_tracker/models/product.dart';
import 'package:shop_tracker/models/supplier.dart';
import 'package:shop_tracker/models/app_settings.dart';
import 'package:shop_tracker/providers/settings_providers.dart';
import 'package:shop_tracker/providers/supplier_providers.dart';
import 'package:shop_tracker/screens/stock/stock_entry_screen.dart';
import 'package:shop_tracker/screens/suppliers/suppliers_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  unknownSupplierTest();
  stockEntryOnCreditWidgetTest();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory dir;
  late DbHelper helper;
  late SupplierRepository repo;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('akery_sup_');
    helper = DbHelper.forPath(p.join(dir.path, 's.db'));
    repo = SupplierRepository(helper);
    await helper.database;
  });

  tearDown(() async {
    await helper.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  Future<int> newSupplier([String name = 'Wholesale Co']) =>
      repo.insert(Supplier(name: name, phone: '+263771111111', createdAt: DateTime.now()));

  SupplierBill bill(int sid, int total, int paid, {DateTime? due, DateTime? date}) =>
      SupplierBill(supplierId: sid, date: date ?? DateTime.now(), total: total, paid: paid, dueDate: due);

  group('bill maths', () {
    test('balance, paid and overdue', () {
      final today = DateTime(2026, 11, 19);
      final b = SupplierBill(supplierId: 1, date: today, total: 10000, paid: 4000, dueDate: DateTime(2026, 11, 18));
      expect(b.balance, 6000);
      expect(b.isPaid, isFalse);
      expect(b.isOverdue(today), isTrue);
      expect(SupplierBill(supplierId: 1, date: today, total: 100, paid: 0, dueDate: today).isOverdue(today), isFalse,
          reason: 'the due day itself is not late');
      expect(SupplierBill(supplierId: 1, date: today, total: 100, paid: 100, dueDate: DateTime(2020)).isOverdue(today), isFalse);
    });
  });

  group('suppliers and payments', () {
    test('a purchase on credit is owed; paying reduces it; payments add up', () async {
      final s = await newSupplier();
      final id = await repo.addBill(bill(s, 10000, 2500, due: DateTime.now().add(const Duration(days: 14))));
      expect(await repo.totalOwed(), 7500);

      await repo.payBill(id, 5000, method: 'EcoCash');
      expect(await repo.totalOwed(), 2500);
      final bills = await repo.billsFor(s);
      expect(bills.single.paid, 7500);
      final pays = await repo.paymentsFor(s);
      expect(pays.map((x) => x.amount).fold<int>(0, (a, b) => a + b), 7500, reason: 'the history adds up to what was paid');
      expect(pays.map((x) => x.method), containsAll(['cash', 'EcoCash']));
    });

    test('cannot pay more than is owed, or zero', () async {
      final s = await newSupplier();
      final id = await repo.addBill(bill(s, 1000, 0));
      await expectLater(repo.payBill(id, 1001), throwsA(isA<SupplierException>()));
      await expectLater(repo.payBill(id, 0), throwsA(isA<SupplierException>()));
      await expectLater(repo.addBill(bill(s, 1000, 1500)), throwsA(isA<SupplierException>()));
      await expectLater(repo.addBill(bill(s, 0, 0)), throwsA(isA<SupplierException>()));
      expect(await repo.totalOwed(), 1000, reason: 'failed payments change nothing');
    });

    test('a lump sum settles the oldest purchases first and is all-or-nothing', () async {
      final s = await newSupplier();
      final old = await repo.addBill(bill(s, 3000, 0, date: DateTime(2026, 1, 1)));
      final mid = await repo.addBill(bill(s, 2000, 0, date: DateTime(2026, 2, 1)));
      final fresh = await repo.addBill(bill(s, 5000, 0, date: DateTime(2026, 3, 1)));

      final touched = await repo.paySupplier(s, 4000);
      expect(touched, 2);
      final byId = {for (final b in await repo.billsFor(s)) b.id!: b};
      expect(byId[old]!.isPaid, isTrue);
      expect(byId[mid]!.paid, 1000);
      expect(byId[fresh]!.paid, 0);

      await expectLater(repo.paySupplier(s, 999999), throwsA(isA<SupplierException>()));
      expect(await repo.totalOwed(), 6000);
    });

    test('balances list: biggest debt first, overdue counted', () async {
      final a = await newSupplier('Alpha');
      final b = await newSupplier('Beta');
      await repo.addBill(bill(a, 1000, 0, due: DateTime.now().subtract(const Duration(days: 3))));
      await repo.addBill(bill(b, 9000, 0, due: DateTime.now().add(const Duration(days: 3))));
      final list = await repo.withBalances();
      expect(list.first.supplier.name, 'Beta');
      expect(list.first.overdue, 0);
      expect(list.last.owing, 1000);
      expect(list.last.overdue, 1000);
    });

    test('a supplier with purchases cannot be deleted; an unused one can', () async {
      final used = await newSupplier('Used');
      final unused = await newSupplier('Unused');
      await repo.addBill(bill(used, 100, 100));
      await expectLater(repo.delete(used), throwsA(isA<SupplierException>()));
      await repo.delete(unused);
      expect((await repo.withBalances()).map((x) => x.supplier.name), ['Used']);
    });

    test('everything goes in the sync queue', () async {
      final s = await newSupplier();
      final id = await repo.addBill(bill(s, 1000, 400));
      await repo.payBill(id, 100);
      final types = (await SyncQueueRepository(helper).pending()).map((q) => q.entityType).toList();
      expect(types, containsAll([T.suppliers, T.supplierBills, T.supplierPayments]));
      expect(types.where((t) => t == T.supplierPayments).length, 2, reason: 'the 400 paid up front and the 100 later');
    });
  });

  group('stock entry on credit', () {
    test('stock and the bill are saved together; a failure saves neither', () async {
      final products = ProductRepository(helper);
      final now = DateTime.now();
      final pid = await products.insert(Product(
          name: 'Roll-on', category: 'Roll-on', costPrice: 100, sellingPrice: 200, createdAt: now, updatedAt: now));
      final s = await newSupplier();

      await products.receiveStock([StockEntryLine(pid, 24, 77)],
          alsoInTxn: (txn) async {
        await SupplierRepository.insertBillInTxn(txn, bill(s, 1850, 0, due: now.add(const Duration(days: 14))));
      });
      expect((await products.getById(pid))!.quantityInStock, 24);
      expect(await repo.totalOwed(), 1850);

      await expectLater(
        products.receiveStock([StockEntryLine(pid, 10, 77)],
            alsoInTxn: (txn) async {
          await SupplierRepository.insertBillInTxn(txn, bill(s, 100, 500)); // paid more than total
        }),
        throwsA(isA<SupplierException>()),
      );
      expect((await products.getById(pid))!.quantityInStock, 24, reason: 'stock is rolled back too');
      expect(await repo.totalOwed(), 1850);
    });
  });

  group('migration', () {
    test('an old database gets the supplier tables without losing data', () async {
      final path = p.join(dir.path, 'old.db');
      final old = DbHelper.forPath(path);
      final db = await old.database;
      await db.execute('DROP TABLE ${T.supplierPayments}');
      await db.execute('DROP TABLE ${T.supplierBills}');
      await db.execute('DROP TABLE ${T.suppliers}');
      await db.setVersion(6);
      await old.close();

      final again = DbHelper.forPath(path);
      final r = SupplierRepository(again);
      final id = await r.insert(Supplier(name: 'After upgrade', createdAt: DateTime.now()));
      expect(id, greaterThan(0));
      await again.close();
    });
  });

  testWidgets('suppliers screen shows what you owe and who', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        suppliersProvider.overrideWith((ref) async => [
              SupplierBalance(Supplier(id: 1, name: 'Wholesale Co', createdAt: DateTime(2026)), 7500, 1000),
              SupplierBalance(Supplier(id: 2, name: 'Paid Up Ltd', createdAt: DateTime(2026)), 0),
            ]),
      ],
      child: const MaterialApp(home: SuppliersScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('You owe suppliers'), findsOneWidget);
    expect(find.text(r'$75.00'), findsWidgets);
    expect(find.text('Wholesale Co'), findsOneWidget);
    expect(find.text('Paid up'), findsOneWidget);
    expect(find.text('overdue'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

void stockEntryOnCreditWidgetTest() {
  testWidgets('stock entry: pick a supplier, say not fully paid, see what you will still owe', (tester) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final now = DateTime(2026, 11, 19);
    final product = Product(
        id: 1, name: 'Roll-on', category: 'Roll-on', costPrice: 100, sellingPrice: 200, quantityInStock: 0,
        createdAt: now, updatedAt: now);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        suppliersProvider.overrideWith((ref) async => [
              SupplierBalance(Supplier(id: 7, name: 'Wholesale Co', createdAt: now), 0),
            ]),
        appSettingsProvider.overrideWith((ref) async => AppSettings()),
      ],
      child: MaterialApp(home: StockEntryScreen(suggested: [(product: product, items: 10)])),
    ));
    await tester.pumpAndSettle();
    expect(find.text('I have not paid all of it yet'), findsOneWidget, reason: 'a supplier is not required');

    await tester.tap(find.byType(DropdownButtonFormField<int?>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wholesale Co').last);
    await tester.pumpAndSettle();
    expect(find.text('I have not paid all of it yet'), findsOneWidget);
    expect(find.textContaining('Saved as fully paid'), findsOneWidget);

    await tester.tap(find.text('I have not paid all of it yet'));
    await tester.pumpAndSettle();
    expect(find.text('Paid now (0 if nothing)'), findsOneWidget);
    expect(find.textContaining('You will still owe'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

void unknownSupplierTest() {
  test('owing without knowing the supplier uses one placeholder "Unknown supplier"', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = Directory.systemTemp.createTempSync('akery_unk_');
    final helper = DbHelper.forPath(p.join(dir.path, 'u.db'));
    final repo = SupplierRepository(helper);
    final a = await repo.unknownSupplierId();
    final b = await repo.unknownSupplierId();
    expect(a, b);
    expect((await repo.withBalances()).length, 1);
    await helper.close();
    dir.deleteSync(recursive: true);
  });
}
