// Renders the app's REAL screens with demo data to PNG files for the store listing.
//
// Run from the project folder:
//     flutter test tool/store_screenshots/capture_test.dart
// Output: store-listing/apkpure/raw/*.png  (1080 x 2340, the real widgets and theme)
//
// This lives in tool/ (not test/) so the normal `flutter test` does not run it.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shop_tracker/core/constants.dart';
import 'package:shop_tracker/core/theme.dart';
import 'package:shop_tracker/data/customer_repository.dart';
import 'package:shop_tracker/data/sale_repository.dart';
import 'package:shop_tracker/models/app_settings.dart';
import 'package:shop_tracker/models/app_user.dart';
import 'package:shop_tracker/models/customer.dart';
import 'package:shop_tracker/models/payment.dart';
import 'package:shop_tracker/models/product.dart';
import 'package:shop_tracker/models/sale.dart';
import 'package:shop_tracker/providers/auth_provider.dart';
import 'package:shop_tracker/providers/customer_providers.dart';
import 'package:shop_tracker/providers/dashboard_providers.dart';
import 'package:shop_tracker/providers/inventory_providers.dart';
import 'package:shop_tracker/providers/report_providers.dart';
import 'package:shop_tracker/providers/sales_providers.dart';
import 'package:shop_tracker/providers/settings_providers.dart';
import 'package:shop_tracker/screens/home/dashboard_screen.dart';
import 'package:shop_tracker/screens/more/backup_screen.dart';
import 'package:shop_tracker/screens/reports/reports_screen.dart';
import 'package:shop_tracker/screens/sales/receipt_screen.dart';
import 'package:shop_tracker/screens/sales/sell_screen.dart';
import 'package:shop_tracker/screens/customers/customers_screen.dart';
import 'package:shop_tracker/screens/stock/stock_hub_screen.dart';
import 'package:shop_tracker/services/receipt_service.dart';

const _logicalW = 360.0;
const _logicalH = 780.0;
const _dpr = 3.0; // 360x780 logical -> 1080x2340 pixels
const _outDir = 'store-listing/apkpure/raw';

// ───────────────────────── demo data ─────────────────────────

Product _p(int id, String name, String cat, String variant, int cost, int price, int qty, int low,
        {String? hs, double? vat}) =>
    Product(
      id: id,
      name: name,
      category: cat,
      sizeOrVariant: variant.isEmpty ? null : variant,
      costPrice: cost,
      sellingPrice: price,
      quantityInStock: qty,
      lowStockLevel: low,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
      hsCode: hs,
      taxPercent: vat,
    );

final _products = <Product>[
  _p(1, 'Perfume Oud', 'Perfume', '100ml', 900, 2000, 10, 3),
  _p(2, 'Perfume Blossom', 'Perfume', '50ml', 550, 1200, 15, 3),
  _p(3, 'Roll-on Fresh', 'Roll-on', '50ml', 120, 300, 40, 8),
  _p(4, 'Roll-on Sport', 'Roll-on', '50ml', 120, 300, 25, 8),
  _p(5, 'Roll-on Lavender', 'Roll-on', '50ml', 130, 350, 3, 8),
  _p(6, 'Foam Bath Vanilla', 'Foam bath', '500ml', 250, 600, 18, 5),
  _p(7, 'Foam Bath Rose', 'Foam bath', '500ml', 250, 600, 12, 5),
  _p(8, 'Foam Bath Citrus', 'Foam bath', '1L', 400, 900, 2, 4),
  _p(9, 'Perfume Ocean', 'Perfume', '100ml', 800, 1800, 0, 3),
  _p(10, 'Ladies Dress', 'Clothes', 'Medium', 600, 1500, 8, 2),
  _p(11, "Men's Shirt", 'Clothes', 'Large', 450, 1200, 14, 3),
  _p(12, 'Gift Pack', 'Other', '', 700, 1600, 6, 2),
];

Customer _c(int id, String name, String phone) =>
    Customer(id: id, name: name, phone: phone, createdAt: DateTime(2026, 1, 1));

final _balances = <CustomerBalance>[
  CustomerBalance(_c(1, 'Tendai Moyo', '+263 77 123 4567'), 4500, 4500),
  CustomerBalance(_c(4, 'Chipo Sibanda', '+263 71 456 7890'), 6000, 0),
  CustomerBalance(_c(2, 'Rudo Ncube', '+263 71 234 5678'), 2000, 0),
  CustomerBalance(_c(3, 'Farai Dube', '+263 77 345 6789'), 0, 0),
  CustomerBalance(_c(5, 'Tafadzwa Moyo', '+263 77 567 8901'), 0, 0),
  CustomerBalance(_c(6, 'Nyasha Ncube', '+263 71 678 9012'), 0, 0),
];

final _user = AppUser(
    id: 1, name: 'Sarah Moyo', email: 'sarah@demoboutique.co.zw', role: UserRole.owner, createdAt: DateTime(2026));

List<DayBar> _week() {
  final now = DateTime.now();
  const totals = [18000, 24000, 9500, 31000, 27500, 42000, 36500];
  return [
    for (var i = 0; i < 7; i++) DayBar(DateTime(now.year, now.month, now.day - (6 - i)), totals[i]),
  ];
}

const _statsToday = PeriodStats(36500, 15800, 500, 29000, 7500);
const _statsYesterday = PeriodStats(31200, 13000, 500, 25000, 6200);

// ───────────────────────── harness ─────────────────────────

Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? 'C:/Users/Admin/flutter/flutter';
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String f) => File('$dir/$f').readAsBytes().then((b) => ByteData.sublistView(b));
  final roboto = FontLoader('Roboto')
    ..addFont(read('roboto-regular.ttf'))
    ..addFont(read('roboto-medium.ttf'))
    ..addFont(read('roboto-bold.ttf'))
    ..addFont(read('roboto-black.ttf'))
    ..addFont(read('roboto-light.ttf'));
  final icons = FontLoader('MaterialIcons')..addFont(read('materialicons-regular.otf'));
  await roboto.load();
  await icons.load();
}

/// The bottom bar the real app shows around its main tabs.
Widget _withTabs(Widget screen, int selected) => Scaffold(
      body: screen,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.point_of_sale), label: 'Sell'),
          NavigationDestination(icon: Icon(Icons.inventory_2_outlined), label: 'Stock'),
          NavigationDestination(icon: Icon(Icons.people_outline), label: 'Customers'),
          NavigationDestination(icon: Icon(Icons.menu), label: 'More'),
        ],
      ),
    );

Future<void> _shot(WidgetTester t, String file, Widget screen, List<Override> overrides) async {
  t.view.physicalSize = const Size(_logicalW * _dpr, _logicalH * _dpr);
  t.view.devicePixelRatio = _dpr;
  addTearDown(t.view.reset);
  // flutter_test draws shadows as hard black outlines; a phone draws soft ones.
  // Switched on only while capturing, and restored before the test ends.
  debugDisableShadows = false;
  final key = GlobalKey();
  await t.pumpWidget(ProviderScope(
    overrides: overrides,
    child: RepaintBoundary(
      key: key,
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: screen),
    ),
  ));
  await t.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 10));
  expect(t.takeException(), isNull, reason: '$file rendered with an error');

  await t.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: _dpr);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final out = File('$_outDir/$file')..createSync(recursive: true);
    out.writeAsBytesSync(bytes!.buffer.asUint8List());
  });
  debugDisableShadows = true;
}

List<Override> _common() => [
      currentUserProvider.overrideWith((ref) => _user),
      appSettingsProvider.overrideWith((ref) async => const AppSettings(shopName: 'Demo Boutique')),
      allProductsProvider.overrideWith((ref) async => _products),
      categoriesProvider.overrideWith((ref) async => defaultCategories),
      allBalancesProvider.overrideWith((ref) async => _balances),
    ];

void main() {
  setUpAll(() async {
    await _loadFonts();
    // like a phone: touch input, so no keyboard-style focus rings are drawn
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTouch;
  });

  testWidgets('01 dashboard', (t) async {
    await _shot(
      t,
      '01_dashboard.png',
      _withTabs(const DashboardScreen(), 0),
      [
        ..._common(),
        periodStatsProvider.overrideWith((ref, p) async => _statsToday),
        previousStatsProvider.overrideWith((ref, p) async => _statsYesterday),
        last7DaysProvider.overrideWith((ref) async => _week()),
        topProductsProvider.overrideWith((ref, p) async => const [
              TopProduct('Perfume Oud 100ml', 14, 28000),
              TopProduct('Roll-on Fresh 50ml', 22, 6600),
              TopProduct('Foam Bath Vanilla 500ml', 9, 5400),
              TopProduct('Perfume Blossom 50ml', 6, 7200),
            ]),
        onlineProvider.overrideWith((ref) => Stream.value(true)),
        lastSyncedProvider.overrideWith((ref) async => DateTime.now().subtract(const Duration(minutes: 12))),
        pendingSyncProvider.overrideWith((ref) async => 0),
        lastBackupProvider.overrideWith((ref) async => DateTime.now().subtract(const Duration(days: 1))),
      ],
    );
  });

  testWidgets('02 sell', (t) async {
    await _shot(
      t,
      '02_sell.png',
      _withTabs(const SellScreen(), 1),
      [
        ..._common(),
        cartProvider.overrideWith((ref) => CartNotifier()
          ..add(_products[0])
          ..add(_products[2])
          ..add(_products[2])
          ..add(_products[5])),
      ],
    );
  });

  testWidgets('03 receipt', (t) async {
    final sale = Sale(
      id: 24,
      customerId: 1,
      date: DateTime.now(),
      totalAmount: 6200,
      amountPaid: 2000,
      balanceDue: 4200,
      paymentType: PaymentType.partial,
      dueDate: DateTime.now().add(const Duration(days: 14)),
      status: SaleStatus.owing,
    );
    final data = ReceiptData(
      sale,
      const [
        ReceiptLine('Perfume Oud 100ml', 2, 2000),
        ReceiptLine('Roll-on Fresh 50ml', 3, 300),
        ReceiptLine('Foam Bath Vanilla 500ml', 2, 600),
      ],
      _c(1, 'Tendai Moyo', '+263 77 123 4567'),
      'Demo Boutique',
      [Payment(id: 1, saleId: 24, customerId: 1, amount: 2000, date: DateTime.now(), method: 'EcoCash')],
    );
    await _shot(
      t,
      '03_receipt.png',
      const ReceiptScreen(saleId: 24),
      [..._common(), receiptProvider.overrideWith((ref, id) async => data)],
    );
  });

  testWidgets('04 customers and credit', (t) async {
    await _shot(t, '04_customers.png', _withTabs(const CustomersScreen(), 3), _common());
  });

  testWidgets('05 stock', (t) async {
    await _shot(t, '05_stock.png', _withTabs(const StockHubScreen(), 2), _common());
  });

  testWidgets('06 reports', (t) async {
    await _shot(
      t,
      '06_reports.png',
      const ReportsScreen(),
      [..._common(), savedReportsProvider.overrideWith((ref) async => <File>[])],
    );
  });

  testWidgets('07 backup', (t) async {
    await _shot(
      t,
      '07_backup.png',
      const BackupScreen(),
      [..._common(), lastBackupProvider.overrideWith((ref) async => DateTime.now().subtract(const Duration(days: 1)))],
    );
  });
}
