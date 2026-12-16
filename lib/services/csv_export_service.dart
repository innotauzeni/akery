import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/constants.dart';
import '../core/csv.dart';
import '../core/db_helper.dart';
import '../data/settings_repository.dart';
import 'report_formatter.dart' show reportMoney;

/// Writes the business data as CSV files (open them in Excel / Google Sheets).
/// products.csv and customers.csv use exactly the columns the importer reads,
/// so they can be re-imported on a new phone.
class CsvExportService {
  CsvExportService({DbHelper? helper, SettingsRepository? settings})
      : _helper = helper ?? DbHelper.instance,
        _settings = settings ?? SettingsRepository();

  final DbHelper _helper;
  final SettingsRepository _settings;

  static const productHeaders = [
    'name',
    'category',
    'size_or_variant',
    'cost_price',
    'selling_price',
    'quantity',
    'low_stock_level',
    'barcode',
    'hs_code',
    'tax_percent',
    'unit',
    'pack_name',
    'pack_size',
    'pack_cost',
  ];

  static const customerHeaders = [
    'name',
    'phone',
    'whatsapp',
    'email',
    'notes',
    'balance_owing',
    'due_date',
  ];

  static final _d = DateFormat('yyyy-MM-dd');
  static final _dt = DateFormat('yyyy-MM-dd HH:mm');

  String _s(Object? v) => v == null ? '' : '$v';
  String _m(Object? cents) => reportMoney((cents as int?) ?? 0);

  /// 15.0 -> "15", null -> "".
  String _taxText(Object? v) => v == null ? '' : (v as num).toString().replaceAll(RegExp(r'\.0$'), '');

  /// All CSV files as {file name: content}.
  Future<Map<String, String>> buildAll() async {
    final db = await _helper.database;

    final products = await db.query(T.products, orderBy: 'name COLLATE NOCASE');
    final customers = await db.rawQuery('''
      SELECT c.*, COALESCE(SUM(s.balance_due), 0) AS owing, MIN(CASE WHEN s.balance_due > 0 THEN s.due_date END) AS next_due
      FROM ${T.customers} c LEFT JOIN ${T.sales} s ON s.customer_id = c.id
      GROUP BY c.id ORDER BY c.name COLLATE NOCASE''');
    final customerNames = {for (final c in customers) c['id'] as int: c['name'] as String};
    final productNames = {
      for (final r in products)
        r['id'] as int: [r['name'], if ((r['size_or_variant'] ?? '') != '') r['size_or_variant']].join(' ')
    };
    final sales = await db.query(T.sales, orderBy: 'date');
    final items = await db.query(T.saleItems, orderBy: 'sale_id, id');
    final payments = await db.query(T.payments, orderBy: 'date');
    final expenses = await db.query(T.expenses, orderBy: 'date');
    final moves = await db.query(T.stockMovements, orderBy: 'date');

    String day(Object? iso) => iso == null ? '' : _d.format(DateTime.parse(iso as String));
    String dayTime(Object? iso) => iso == null ? '' : _dt.format(DateTime.parse(iso as String));

    return {
      'products.csv': Csv.encode([
        productHeaders,
        for (final r in products)
          [
            _s(r['name']),
            _s(r['category']),
            _s(r['size_or_variant']),
            _m(r['cost_price']),
            _m(r['selling_price']),
            _s(r['quantity_in_stock']),
            _s(r['low_stock_level']),
            _s(r['barcode']),
            _s(r['hs_code']),
            _taxText(r['tax_percent']),
            _s(r['unit']),
            _s(r['pack_name']),
            ((r['pack_size'] as int?) ?? 1) > 1 ? _s(r['pack_size']) : '',
            r['pack_cost'] == null ? '' : _m(r['pack_cost']),
          ]
      ]),
      'customers.csv': Csv.encode([
        customerHeaders,
        for (final r in customers)
          [
            _s(r['name']),
            _s(r['phone']),
            _s(r['whatsapp_number']),
            _s(r['email']),
            _s(r['notes']),
            _m(r['owing']),
            (r['owing'] as int? ?? 0) > 0 ? day(r['next_due']) : '',
          ]
      ]),
      'sales.csv': Csv.encode([
        ['sale_id', 'date', 'customer', 'total', 'paid', 'balance', 'payment_type', 'due_date', 'status', 'kind'],
        for (final r in sales)
          [
            _s(r['id']),
            dayTime(r['date']),
            customerNames[r['customer_id']] ?? 'Walk-in',
            _m(r['total_amount']),
            _m(r['amount_paid']),
            _m(r['balance_due']),
            _s(r['payment_type']),
            day(r['due_date']),
            _s(r['status']),
            _s(r['kind']),
          ]
      ]),
      'sale_items.csv': Csv.encode([
        ['sale_id', 'product', 'quantity', 'unit_price', 'unit_cost'],
        for (final r in items)
          [
            _s(r['sale_id']),
            productNames[r['product_id']] ?? '',
            _s(r['quantity']),
            _m(r['unit_price']),
            _m(r['unit_cost']),
          ]
      ]),
      'payments.csv': Csv.encode([
        ['payment_id', 'sale_id', 'customer', 'date', 'amount', 'method'],
        for (final r in payments)
          [
            _s(r['id']),
            _s(r['sale_id']),
            customerNames[r['customer_id']] ?? '',
            dayTime(r['date']),
            _m(r['amount']),
            _s(r['method']),
          ]
      ]),
      'expenses.csv': Csv.encode([
        ['date', 'description', 'category', 'amount'],
        for (final r in expenses)
          [dayTime(r['date']), _s(r['description']), _s(r['category']), _m(r['amount'])]
      ]),
      'stock_movements.csv': Csv.encode([
        ['date', 'product', 'type', 'quantity', 'cost_price', 'note'],
        for (final r in moves)
          [
            dayTime(r['date']),
            productNames[r['product_id']] ?? '',
            _s(r['type']),
            _s(r['quantity']),
            _m(r['cost_price']),
            _s(r['note']),
          ]
      ]),
    };
  }

  /// Writes all CSV files into the exports folder (one sub-folder per export).
  Future<List<File>> exportAll({DateTime? now}) async {
    final time = now ?? DateTime.now();
    final dir = Directory(p.join((await getApplicationDocumentsDirectory()).path, 'exports',
        DateFormat('yyyyMMdd_HHmm').format(time)));
    await dir.create(recursive: true);
    final files = <File>[];
    for (final e in (await buildAll()).entries) {
      // a UTF-8 BOM makes Excel show names with accents correctly
      files.add(await File(p.join(dir.path, e.key)).writeAsString('﻿${e.value}', flush: true));
    }
    await _settings.set(SK.lastBackup, time.toIso8601String());
    return files;
  }
}

/// Blank, ready-to-fill import files (with one example row each).
class CsvTemplates {
  static String products() => Csv.encode([
        CsvExportService.productHeaders,
        ['Roll-on', 'Roll-on', '50ml', '1.50', '3.00', '20', '5', '', '33072000', '15', 'each', '', '', ''],
        ['Perfume', 'Perfume', '100ml', '8.00', '15.00', '12', '3', '', '33030010', '15', 'bottle', 'case', '12', '96.00'],
      ]);

  static String customers() => Csv.encode([
        CsvExportService.customerHeaders,
        ['Tendai Moyo', '+263771234567', '', 'tendai@example.com', 'Neighbour', '25.00', '2026-12-31'],
        ['Rudo Ncube', '+263712345678', '', '', '', '0', ''],
      ]);
}
