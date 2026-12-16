import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shop_tracker/core/csv.dart';
import 'package:shop_tracker/core/db_helper.dart';
import 'package:shop_tracker/data/customer_repository.dart';
import 'package:shop_tracker/data/payment_repository.dart';
import 'package:shop_tracker/data/product_repository.dart';
import 'package:shop_tracker/data/sale_repository.dart';
import 'package:shop_tracker/data/settings_repository.dart';
import 'package:shop_tracker/models/payment.dart';
import 'package:shop_tracker/services/csv_export_service.dart';
import 'package:shop_tracker/services/csv_import_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  fiscalColumnTests();

  group('Csv parser', () {
    test('quotes, commas, escaped quotes and line breaks inside fields', () {
      final rows = Csv.parse('name,note\r\n"Soap, big","He said ""hi"""\r\n"Two\nlines",x\r\n');
      expect(rows, [
        ['name', 'note'],
        ['Soap, big', 'He said "hi"'],
        ['Two\nlines', 'x'],
      ]);
    });

    test('Excel BOM, blank lines and semicolon separators', () {
      final rows = Csv.parse('﻿name;price\n\nRoll-on;3,50\n');
      expect(rows, [
        ['name', 'price'],
        ['Roll-on', '3,50'],
      ]);
    });

    test('header names are matched loosely', () {
      final (headers, records) = Csv.parseWithHeader('Selling Price, NAME ,size-or-variant\n3,Soap,50ml');
      expect(headers, ['selling_price', 'name', 'size_or_variant']);
      expect(records.single['name'], 'Soap');
      expect(records.single['selling_price'], '3');
    });

    test('encode then parse gives back the same data', () {
      final data = [
        ['a', 'b,c', 'd"e'],
        ['1', '', 'line\nbreak'],
      ];
      expect(Csv.parse(Csv.encode(data)), data);
    });
  });

  group('CSV import / export', () {
    late Directory dir;
    late DbHelper helper;
    late ProductRepository products;
    late CustomerRepository customers;
    late SaleRepository sales;
    late PaymentRepository payments;
    late SettingsRepository settings;
    late CsvImportService importer;

    CsvImportService importerFor(DbHelper h) => CsvImportService(
        products: ProductRepository(h),
        customers: CustomerRepository(h),
        sales: SaleRepository(h),
        settings: SettingsRepository(h));

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('akery_csv_');
      helper = DbHelper.forPath(p.join(dir.path, 'a.db'));
      products = ProductRepository(helper);
      customers = CustomerRepository(helper);
      sales = SaleRepository(helper);
      payments = PaymentRepository(helper);
      settings = SettingsRepository(helper);
      importer = importerFor(helper);
      await helper.database;
    });

    tearDown(() async {
      await helper.close();
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    test('products: new ones get opening stock and categories; existing ones only get new prices', () async {
      const csv = 'Name,Category,Variant,Cost,Price,Qty,Low stock\n'
          'Roll-on,Roll-on,50ml,1.50,3.00,20,5\n'
          'Perfume,Fragrance,100ml,8,15,12,3\n';
      final r1 = await importer.importProducts(csv);
      expect(r1.created, 2);
      expect(r1.errors, isEmpty);

      final all = await products.getAll();
      final roll = all.firstWhere((p) => p.name == 'Roll-on');
      expect(roll.quantityInStock, 20);
      expect(roll.costPrice, 150);
      expect(roll.sellingPrice, 300);
      expect(roll.sizeOrVariant, '50ml');
      expect((await settings.get(SK.categories))!, contains('Fragrance')); // new category added

      // a second file: same product, new price and a different quantity
      final r2 = await importer.importProducts('name,variant,price,qty\nroll-on,50ML,3.50,999\n');
      expect(r2.updated, 1);
      expect(r2.created, 0);
      final again = (await products.getAll()).firstWhere((p) => p.name == 'Roll-on');
      expect(again.sellingPrice, 350);
      expect(again.quantityInStock, 20); // stock is never overwritten by an import
      expect((await products.getAll()), hasLength(2));
    });

    test('products: a bad row is reported and the rest still import', () async {
      final r = await importer.importProducts('name,qty,price\n,5,1\nSoap,abc,2\nTowel,3,4\n');
      expect(r.created, 1);
      expect(r.skipped, 2);
      expect(r.errors.first, contains('Row 2'));
      expect(r.errors.last, contains('Row 3'));
    });

    test('a file without a name column is refused with a clear message', () async {
      final r = await importer.importProducts('item,qty\nSoap,3\n');
      expect(r.created, 0);
      expect(r.errors.single, contains('"name" column'));
    });

    test('customers: an amount owing becomes a balance brought forward, not a sale', () async {
      final r = await importer.importCustomers(
          'name,phone,balance_owing,due_date\nTendai,+263 77 123 4567,25.00,2030-01-31\nRudo,+263712345678,0,\n');
      expect(r.created, 2);
      expect(r.openingBalances, 1);

      final tendai = (await customers.withBalances()).firstWhere((b) => b.customer.name == 'Tendai');
      expect(tendai.totalOwing, 2500);
      expect(tendai.overdue, 0); // due in 2030

      // it is not counted as sales, credit given, or a sale in the daily list
      final from = DateTime(2000), to = DateTime(2100);
      expect(await sales.salesTotal(from, to), 0);
      expect(await sales.creditOutstanding(from, to), 0);
      expect(await sales.between(from, to), isEmpty);
      expect(await sales.dailyBreakdown(from, to), isEmpty);
      expect(await sales.grossProfit(from, to), 0);

      // but it is real money owed: paying it works and clears it
      await payments.payCustomer(tendai.customer.id!, 2500, 'cash');
      final after = (await customers.withBalances()).firstWhere((b) => b.customer.name == 'Tendai');
      expect(after.totalOwing, 0);
    });

    test('customers: importing the same file twice never doubles a balance', () async {
      const csv = 'name,phone,balance_owing\nTendai,+263771234567,25.00\n';
      await importer.importCustomers(csv);
      final r2 = await importer.importCustomers(csv);
      expect(r2.created, 0);
      expect(r2.updated, 1);
      final all = await customers.withBalances();
      expect(all, hasLength(1));
      expect(all.single.totalOwing, 2500);
    });

    test('an imported debt with a past due date is overdue straight away', () async {
      await importer.importCustomers('name,balance_owing,due_date\nOld debt,10,2020-01-01\n');
      expect((await customers.withBalances()).single.overdue, 1000);
      expect(await sales.overdueCustomerCount(), 1);
    });

    test('export -> import on a fresh database brings back stock, prices, customers and debts', () async {
      // data on the "old phone"
      await importer.importProducts('name,category,price,cost,qty\nRoll-on,Roll-on,3,1.5,20\nPerfume,Perfume,15,8,7\n');
      await importer.importCustomers('name,phone,balance_owing,due_date\nTendai,+263771234567,25,2030-06-30\n');

      final csv = await CsvExportService(helper: helper, settings: settings).buildAll();
      expect(csv.keys, containsAll(['products.csv', 'customers.csv', 'sales.csv', 'sale_items.csv',
          'payments.csv', 'expenses.csv', 'stock_movements.csv']));

      // the "new phone"
      final helper2 = DbHelper.forPath(p.join(dir.path, 'b.db'));
      addTearDown(helper2.close);
      final importer2 = importerFor(helper2);
      expect((await importer2.importProducts(csv['products.csv']!)).created, 2);
      expect((await importer2.importCustomers(csv['customers.csv']!)).openingBalances, 1);

      final p2 = ProductRepository(helper2);
      final roll = (await p2.getAll()).firstWhere((p) => p.name == 'Roll-on');
      expect(roll.quantityInStock, 20);
      expect(roll.sellingPrice, 300);
      expect(roll.costPrice, 150);
      final owing = (await CustomerRepository(helper2).withBalances()).single;
      expect(owing.customer.name, 'Tendai');
      expect(owing.totalOwing, 2500);
    });

    test('opening balance receipts and statements are labelled, and payments are tracked', () async {
      await importer.importCustomers('name,balance_owing,due_date\nTendai,40,2030-01-01\n');
      final c = (await customers.getAll()).single;
      final owed = (await sales.forCustomer(c.id!)).single;
      expect(owed.isOpening, isTrue);
      expect(owed.balanceDue, 4000);
      await payments.addPayment(Payment(saleId: owed.id!, customerId: c.id, amount: 1500, date: DateTime.now()));
      expect((await sales.getById(owed.id!))!.balanceDue, 2500);
    });
  });

  test('database upgrade 3 -> 4 adds sales.kind with default "sale"', () async {
    final dir = Directory.systemTemp.createTempSync('akery_mig_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = p.join(dir.path, 'old.db');
    final old = await databaseFactoryFfi.openDatabase(path,
        options: OpenDatabaseOptions(
            version: 3,
            onCreate: (db, _) async {
              await db.execute('CREATE TABLE sales(id INTEGER PRIMARY KEY, total_amount INTEGER)');
              // later migrations (v5) also run when upgrading, so their tables must exist
              await db.execute('CREATE TABLE products(id INTEGER PRIMARY KEY, name TEXT)');
              await db.execute('CREATE TABLE users(id INTEGER PRIMARY KEY, name TEXT)');
              await db.insert('sales', {'id': 1, 'total_amount': 500});
            }));
    await old.close();

    final helper = DbHelper.forPath(path);
    addTearDown(helper.close);
    final db = await helper.database; // runs the 3 -> 4 migration
    final row = (await db.query('sales')).single;
    expect(row['kind'], 'sale');
    expect(await db.getVersion(), DbHelper.schemaVersion);
  });
}

/// HS code and VAT % columns (used by the Fiscal link).
void fiscalColumnTests() {
  group('CSV hs_code / tax_percent', () {
    late Directory dir;
    late DbHelper helper;
    late ProductRepository products;
    late CsvImportService importer;

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('akery_csvfiscal_');
      helper = DbHelper.forPath(p.join(dir.path, 'c.db'));
      products = ProductRepository(helper);
      importer = CsvImportService(
          products: products,
          customers: CustomerRepository(helper),
          sales: SaleRepository(helper),
          settings: SettingsRepository(helper));
      await helper.database;
    });

    tearDown(() async {
      await helper.close();
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    test('valid HS code and VAT are imported; invalid ones skip only that row', () async {
      final r = await importer.importProducts(
          'name,qty,hs_code,VAT %\nA,1,33072000,15\nB,1,123,15\nC,1,33072000,150\nD,1,,0\n');
      expect(r.created, 2);
      expect(r.errors, hasLength(2));
      expect(r.errors[0], contains('HS code'));
      expect(r.errors[1], contains('VAT'));
      final all = await products.getAll();
      expect(all.firstWhere((p) => p.name == 'A').hsCode, '33072000');
      expect(all.firstWhere((p) => p.name == 'A').taxPercent, 15);
      expect(all.firstWhere((p) => p.name == 'D').taxPercent, 0); // zero-rated is not "unknown"
      expect(all.firstWhere((p) => p.name == 'D').hsCode, isNull);
    });

    test('re-importing without the columns keeps the HS code and VAT already stored', () async {
      await importer.importProducts('name,qty,hs_code,tax_percent\nA,1,33072000,15\n');
      await importer.importProducts('name,price\nA,9\n');
      final a = (await products.getAll()).single;
      expect(a.sellingPrice, 900);
      expect(a.hsCode, '33072000');
      expect(a.taxPercent, 15);
    });

    test('export writes them in the same columns the importer reads (round trip)', () async {
      await importer.importProducts('name,qty,hs_code,tax_percent\nA,1,33072000,15\nB,2,,7.5\n');
      final csv = (await CsvExportService(helper: helper, settings: SettingsRepository(helper)).buildAll())['products.csv']!;
      final (headers, rows) = Csv.parseWithHeader(csv);
      expect(headers, containsAll(['hs_code', 'tax_percent']));
      expect(rows.firstWhere((r) => r['name'] == 'A')['hs_code'], '33072000');
      expect(rows.firstWhere((r) => r['name'] == 'A')['tax_percent'], '15'); // not "15.0"
      expect(rows.firstWhere((r) => r['name'] == 'B')['tax_percent'], '7.5');
    });
  });
}
