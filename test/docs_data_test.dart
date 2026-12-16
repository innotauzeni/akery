import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shop_tracker/core/db_helper.dart';
import 'package:shop_tracker/data/customer_repository.dart';
import 'package:shop_tracker/data/product_repository.dart';
import 'package:shop_tracker/data/sale_repository.dart';
import 'package:shop_tracker/data/settings_repository.dart';
import 'package:shop_tracker/services/csv_export_service.dart';
import 'package:shop_tracker/services/csv_import_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// The CSV files shipped in docs/ must import cleanly, and the in-app templates
/// must match the headers the manual describes.
void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory dir;
  late DbHelper helper;
  late CsvImportService importer;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('akery_docs_');
    helper = DbHelper.forPath(p.join(dir.path, 'd.db'));
    importer = CsvImportService(
        products: ProductRepository(helper),
        customers: CustomerRepository(helper),
        sales: SaleRepository(helper),
        settings: SettingsRepository(helper));
    await helper.database;
  });

  tearDown(() async {
    await helper.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  String read(String path) => File(path).readAsStringSync();

  test('docs/sample-data/demo_products.csv imports all 12 products with no errors', () async {
    final r = await importer.importProducts(read('docs/sample-data/demo_products.csv'));
    expect(r.errors, isEmpty);
    expect(r.created, 12);
    final all = await ProductRepository(helper).getAll();
    expect(all.where((p) => p.isLowStock && p.quantityInStock > 0), isNotEmpty); // low-stock demo
    expect(all.where((p) => p.quantityInStock == 0), isNotEmpty); // out-of-stock demo
  });

  test('docs/sample-data/demo_customers.csv imports 6 customers, 3 owing, one already overdue', () async {
    final r = await importer.importCustomers(read('docs/sample-data/demo_customers.csv'));
    expect(r.errors, isEmpty);
    expect(r.created, 6);
    expect(r.openingBalances, 3);
    final balances = await CustomerRepository(helper).withBalances();
    final tendai = balances.firstWhere((b) => b.customer.name == 'Tendai Moyo');
    expect(tendai.totalOwing, 4500);
    expect(tendai.overdue, 4500); // due 2026-10-15 – already overdue for the demo
    expect(balances.fold<int>(0, (s, b) => s + b.totalOwing), 12500);
  });

  test('docs/templates import cleanly', () async {
    final p1 = await importer.importProducts(read('docs/templates/products_template.csv'));
    final c1 = await importer.importCustomers(read('docs/templates/customers_template.csv'));
    expect(p1.errors, isEmpty);
    expect(c1.errors, isEmpty);
    expect(p1.created, 2);
    expect(c1.created, 2);
  });

  test('in-app templates use the same columns the manual describes', () {
    expect(CsvExportService.productHeaders,
        ['name', 'category', 'size_or_variant', 'cost_price', 'selling_price', 'quantity', 'low_stock_level', 'barcode', 'hs_code', 'tax_percent', 'unit', 'pack_name', 'pack_size', 'pack_cost']);
    expect(CsvExportService.customerHeaders,
        ['name', 'phone', 'whatsapp', 'email', 'notes', 'balance_owing', 'due_date']);
    expect(read('docs/templates/products_template.csv').split('\n').first.trim(),
        CsvExportService.productHeaders.join(','));
    expect(read('docs/templates/customers_template.csv').split('\n').first.trim(),
        CsvExportService.customerHeaders.join(','));
  });
}
