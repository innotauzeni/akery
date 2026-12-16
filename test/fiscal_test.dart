import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:shop_tracker/core/db_helper.dart';
import 'package:shop_tracker/data/product_repository.dart';
import 'package:shop_tracker/data/settings_repository.dart';
import 'package:shop_tracker/models/product.dart';
import 'package:shop_tracker/services/fiscal_api.dart';
import 'package:shop_tracker/services/fiscal_sync.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Product prod(int id, String name,
        {String? variant,
        String? barcode,
        String? hs,
        double? vat,
        int cost = 150,
        int price = 300,
        int qty = 20,
        DateTime? sent}) =>
    Product(
      id: id,
      name: name,
      category: 'Roll-on',
      sizeOrVariant: variant,
      costPrice: cost,
      sellingPrice: price,
      quantityInStock: qty,
      lowStockLevel: 5,
      barcode: barcode,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      hsCode: hs,
      taxPercent: vat,
      fiscalSyncedAt: sent,
    );

String loginJson({String access = 'access-1', String refresh = 'refresh-1', bool mfa = false}) => jsonEncode({
      'accessToken': mfa ? '' : access,
      'refreshToken': mfa ? '' : refresh,
      'expiresAt': '2026-11-18T12:00:00Z',
      'user': {
        'id': 'u1',
        'clientName': 'Demo Boutique (Pvt) Ltd',
        'email': 'owner@demo.co.zw',
        'userName': 'owner',
        'name': 'Sarah',
        'surname': 'Moyo',
        'roles': ['ClientAdmin'],
        'mustChangePassword': false,
      },
      'permissions': ['inventory.view', 'inventory.manage', 'receipts.view'],
      'billingLocked': false,
      'demoOnly': true,
      'mfaRequired': mfa,
      if (mfa) 'mfaToken': 'mfa-token-xyz',
    });

http.Response ok(String body) => http.Response(body, 200, headers: {'content-type': 'application/json'});

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  fiscalInventoryErrorTests();

  group('FiscalApi sign-in', () {
    test('login posts identifier + password and reads the session', () async {
      late http.Request seen;
      final saved = <FiscalSession>[];
      final api = FiscalApi(
        baseUrl: 'https://fiscalapi.example.com/',
        client: MockClient((r) async {
          seen = r;
          return ok(loginJson());
        }),
        onSession: saved.add,
      );
      final s = await api.login('  owner@demo.co.zw ', 'secret-pass');

      expect(seen.url.toString(), 'https://fiscalapi.example.com/api/v1/auth/login');
      expect(jsonDecode(seen.body), {'identifier': 'owner@demo.co.zw', 'password': 'secret-pass'});
      expect(seen.headers.containsKey('Authorization'), isFalse);
      expect(s.companyName, 'Demo Boutique (Pvt) Ltd');
      expect(s.userName, 'Sarah Moyo');
      expect(s.email, 'owner@demo.co.zw');
      expect(s.canManageStock, isTrue);
      expect(s.demoOnly, isTrue);
      expect(saved.single.refreshToken, 'refresh-1'); // handed over for safe storage
    });

    test('two-step sign-in: the code goes to /auth/login/mfa with the mfaToken', () async {
      final calls = <String>[];
      late Map body2;
      final api = FiscalApi(
        baseUrl: 'https://f.example.com',
        client: MockClient((r) async {
          calls.add(r.url.path);
          if (r.url.path.endsWith('/login')) return ok(loginJson(mfa: true));
          body2 = jsonDecode(r.body) as Map;
          return ok(loginJson());
        }),
      );
      final first = await api.login('owner', 'pw');
      expect(first.needsMfaCode, isTrue);
      expect(first.accessToken, isEmpty);

      final second = await api.loginMfa(first.mfaToken!, ' 123456 ');
      expect(calls, ['/api/v1/auth/login', '/api/v1/auth/login/mfa']);
      expect(body2, {'mfaToken': 'mfa-token-xyz', 'code': '123456'});
      expect(second.needsMfaCode, isFalse);
      expect(second.accessToken, 'access-1');
    });

    test('wrong password is a clear message, not a crash', () async {
      final api = FiscalApi(
        baseUrl: 'https://f.example.com',
        client: MockClient((r) async => http.Response(
            jsonEncode({'title': 'Invalid credentials', 'errorCode': 'AUTH001'}), 401,
            headers: {'content-type': 'application/problem+json'})),
      );
      await expectLater(
          api.login('x', 'y'),
          throwsA(isA<FiscalException>()
              .having((e) => e.code, 'code', 'AUTH001')
              .having((e) => e.message, 'message', 'Invalid credentials')
              .having((e) => e.unauthorized, 'unauthorized', isTrue)));
    });
  });

  group('FiscalApi requests', () {
    test('an expired access token is refreshed once, the new refresh token is kept, and the call is retried', () async {
      var itemCalls = 0;
      final tokens = <String>[];
      final saved = <String>[];
      final api = FiscalApi(
        baseUrl: 'https://f.example.com',
        refreshToken: 'refresh-old',
        onSession: (s) => saved.add(s.refreshToken),
        client: MockClient((r) async {
          if (r.url.path.endsWith('/auth/refresh')) {
            expect(jsonDecode(r.body), {'refreshToken': 'refresh-old'});
            return ok(loginJson(access: 'access-new', refresh: 'refresh-new'));
          }
          itemCalls++;
          tokens.add(r.headers['Authorization'] ?? '');
          return ok('[]');
        }),
      );
      expect(await api.items(), isEmpty);
      // first call had no access token yet -> refreshed before sending
      expect(tokens.single, 'Bearer access-new');
      expect(saved, ['refresh-new']);
      expect(itemCalls, 1);
    });

    test('a 401 from the server triggers one refresh and a retry', () async {
      var n = 0;
      final sentTokens = <String>[];
      final api = FiscalApi(
        baseUrl: 'https://f.example.com',
        client: MockClient((r) async {
          if (r.url.path.endsWith('/auth/login')) return ok(loginJson(access: 'a1', refresh: 'r1'));
          if (r.url.path.endsWith('/auth/refresh')) return ok(loginJson(access: 'a2', refresh: 'r2'));
          n++;
          sentTokens.add(r.headers['Authorization']!);
          return n == 1 ? http.Response('{}', 401) : ok('[]');
        }),
      );
      await api.login('o', 'p');
      await api.items();
      expect(sentTokens, ['Bearer a1', 'Bearer a2']);
    });

    test('402 means the subscription needs paying', () async {
      final api = FiscalApi(
        baseUrl: 'https://f.example.com',
        refreshToken: 'r',
        client: MockClient((r) async {
          if (r.url.path.endsWith('/auth/refresh')) return ok(loginJson());
          return http.Response(
              jsonEncode({'title': 'Please pay your first invoice.', 'errorCode': 'PAYMENT_REQUIRED'}), 402);
        }),
      );
      await expectLater(api.items(),
          throwsA(isA<FiscalException>().having((e) => e.needsPayment, 'needsPayment', isTrue)));
    });

    test('no internet is reported as noConnection', () async {
      final api = FiscalApi(
        baseUrl: 'https://f.example.com',
        client: MockClient((r) async => throw const SocketException('Failed host lookup')),
      );
      await expectLater(api.login('a', 'b'),
          throwsA(isA<FiscalException>().having((e) => e.noConnection, 'noConnection', isTrue)));
    });

    test('check and import send the rows to the right endpoints with a bearer token', () async {
      final seen = <http.Request>[];
      final api = FiscalApi(
        baseUrl: 'https://f.example.com',
        client: MockClient((r) async {
          if (r.url.path.endsWith('/auth/login')) return ok(loginJson());
          seen.add(r);
          return r.url.path.endsWith('/check')
              ? ok(jsonEncode({'newItems': 2, 'updatedItems': 1, 'unchanged': 0, 'problems': <String>[], 'warnings': ['w'], 'canPost': true}))
              : ok(jsonEncode({'created': 2, 'updated': 1, 'categories': 1}));
        }),
      );
      await api.login('o', 'p');
      final rows = [
        {'code': 'AK-1', 'name': 'Roll-on'}
      ];
      final check = await api.checkItems(rows, date: DateTime(2026, 11, 5));
      final res = await api.importItems(rows, date: DateTime(2026, 11, 5));

      expect(seen[0].url.path, '/api/v1/inventory/import/items/check');
      expect(seen[1].url.path, '/api/v1/inventory/import/items');
      expect(seen[0].headers['Authorization'], 'Bearer access-1');
      expect(jsonDecode(seen[0].body), {'rows': rows, 'date': '2026-11-05', 'updateExisting': true});
      expect(check.newItems, 2);
      expect(check.updatedItems, 1);
      expect(check.canPost, isTrue);
      expect(check.warnings, ['w']);
      expect((res.created, res.updated, res.categories), (2, 1, 1));
    });
  });

  group('FiscalMapper', () {
    test('rows: code = barcode or AK-id, money in units, optional fields left out', () {
      final rows = FiscalMapper.rows([
        prod(1, 'Roll-on', variant: '50ml', barcode: '6001234567890', hs: '33072000', vat: 15),
        prod(2, 'Perfume', cost: 0),
      ], currency: 'zwg');

      expect(rows[0]['code'], '6001234567890');
      expect(rows[0]['name'], 'Roll-on 50ml');
      expect(rows[0]['barcode'], '6001234567890');
      expect(rows[0]['hsCode'], '33072000');
      expect(rows[0]['taxPercent'], 15);
      expect(rows[0]['sellingPrice'], 3.0);
      expect(rows[0]['cost'], 1.5);
      expect(rows[0]['currency'], 'ZWG');
      expect(rows[0]['reorderLevel'], 5);

      expect(rows[1]['code'], 'AK-2');
      expect(rows[1].containsKey('hsCode'), isFalse);
      expect(rows[1].containsKey('taxPercent'), isFalse);
      expect(rows[1].containsKey('cost'), isFalse); // no cost known
      expect(rows[1].containsKey('barcode'), isFalse);
    });

    test('an invalid HS code is not sent, so it cannot block the whole import', () {
      final r = FiscalMapper.rows([prod(1, 'A', hs: '123')]).single;
      expect(r.containsKey('hsCode'), isFalse);
      expect(Product.isValidHsCode('1234'), isTrue);
      expect(Product.isValidHsCode('123456'), isTrue);
      expect(Product.isValidHsCode('12345678'), isTrue);
      expect(Product.isValidHsCode('12345'), isFalse);
      expect(Product.isValidHsCode(null), isFalse);
    });

    test('duplicate barcodes and duplicate names are made unique', () {
      final rows = FiscalMapper.rows([
        prod(1, 'Soap', barcode: '111'),
        prod(2, 'Soap', barcode: '111'),
      ]);
      expect(rows[0]['code'], '111');
      expect(rows[1]['code'], 'AK-2');
      expect(rows[0]['name'], 'Soap (#1)');
      expect(rows[1]['name'], 'Soap (#2)');
    });

    test('opening stock is sent only the first time, only with a cost, and only when asked', () {
      final fresh = prod(1, 'A');
      final already = prod(2, 'B', sent: DateTime(2026, 5, 1));
      final noCost = prod(3, 'C', cost: 0);
      final empty = prod(4, 'D', qty: 0);

      bool has(Product x, bool ask) =>
          FiscalMapper.rows([x], openingStock: ask).single.containsKey('openingQuantity');

      expect(has(fresh, true), isTrue);
      expect(FiscalMapper.rows([fresh], openingStock: true).single['openingQuantity'], 20);
      expect(has(fresh, false), isFalse); // off by default
      expect(has(already, true), isFalse); // sent before: never twice (Fiscal would add it again)
      expect(has(noCost, true), isFalse); // Fiscal needs a cost for opening stock
      expect(has(empty, true), isFalse);
    });

    test('readiness counts what is missing', () {
      final r = FiscalMapper.readiness([
        prod(1, 'A', hs: '33072000', vat: 15, sent: DateTime(2026)),
        prod(2, 'B'),
        prod(3, 'C', cost: 0),
      ]);
      expect((r.total, r.missingHs, r.missingVat, r.neverSent, r.withoutCost), (3, 2, 2, 2, 1));
    });

    test('currency falls back to USD when it is not 3 letters', () {
      expect(FiscalMapper.currencyOrDefault('zwg'), 'ZWG');
      expect(FiscalMapper.currencyOrDefault(' usd '), 'USD');
      expect(FiscalMapper.currencyOrDefault('dollars'), 'USD');
      expect(FiscalMapper.currencyOrDefault(null), 'USD');
    });

    test('items already in Akery are not offered again (by code, barcode or name)', () {
      final mine = [prod(1, 'Roll-on', variant: '50ml', barcode: '999'), prod(2, 'Perfume')];
      FiscalItem f(String id, String name, {String? code, String? barcode, bool active = true}) =>
          FiscalItem(id: id, name: name, code: code, barcode: barcode, isActive: active);
      final missing = FiscalSyncService.missingHere([
        f('a', 'Whatever', code: '999'), // barcode used as code
        f('b', 'Something', code: 'AK-2'), // our own AK- code
        f('c', 'perfume'), // same name
        f('d', 'Roll-on 50ml'), // same name with size
        f('e', 'Brand new item', code: 'X1'),
        f('g', 'Inactive thing', active: false),
      ], mine);
      expect(missing.map((e) => e.id), ['e']);
    });
  });

  group('FiscalSyncService with a database', () {
    late Directory dir;
    late DbHelper helper;
    late ProductRepository products;
    late SettingsRepository settings;

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('akery_fiscal_');
      helper = DbHelper.forPath(p.join(dir.path, 'f.db'));
      products = ProductRepository(helper);
      settings = SettingsRepository(helper);
      await helper.database;
    });

    tearDown(() async {
      await helper.close();
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    Future<int> add(String name, {int qty = 10, int cost = 100, int price = 250, String? hs, double? vat}) {
      final now = DateTime.now();
      return products.insert(Product(
          name: name,
          category: 'Perfume',
          costPrice: cost,
          sellingPrice: price,
          quantityInStock: qty,
          createdAt: now,
          updatedAt: now,
          hsCode: hs,
          taxPercent: vat));
    }

    FiscalApi fakeFiscal(List<http.Request> log, {List<Map<String, Object?>> items = const []}) => FiscalApi(
          baseUrl: 'https://f.example.com',
          refreshToken: 'r',
          client: MockClient((r) async {
            if (r.url.path.endsWith('/auth/refresh')) return ok(loginJson());
            log.add(r);
            if (r.url.path.endsWith('/check')) {
              return ok(jsonEncode({'newItems': 2, 'updatedItems': 0, 'unchanged': 0, 'problems': <String>[], 'warnings': <String>[], 'canPost': true}));
            }
            if (r.url.path.endsWith('/import/items')) return ok(jsonEncode({'created': 2, 'updated': 0, 'categories': 1}));
            return ok(jsonEncode(items)); // GET /inventory/items
          }),
        );

    test('push sends every product, marks them sent, and a second push carries no opening stock', () async {
      await add('Perfume Oud', qty: 10, hs: '33030010', vat: 15);
      await add('Perfume Blossom', qty: 5);
      final log = <http.Request>[];
      final svc = FiscalSyncService(api: fakeFiscal(log), products: products, settings: settings);

      final first = await svc.push(openingStock: true, currency: 'USD');
      expect(first.sent, 2);
      expect(first.openingSent, 2);
      final body1 = jsonDecode(log.last.body) as Map;
      expect((body1['rows'] as List).every((r) => (r as Map).containsKey('openingQuantity')), isTrue);
      expect((await products.getAll()).every((p) => p.fiscalSyncedAt != null), isTrue);
      expect(await settings.get(SK.fiscalLastPush), isNotNull);

      final second = await svc.push(openingStock: true, currency: 'USD');
      expect(second.openingSent, 0);
      final body2 = jsonDecode(log.last.body) as Map;
      expect((body2['rows'] as List).any((r) => (r as Map).containsKey('openingQuantity')), isFalse);
    });

    test('check changes nothing on the phone', () async {
      await add('Perfume Oud');
      final svc = FiscalSyncService(api: fakeFiscal([]), products: products, settings: settings);
      final c = await svc.check();
      expect(c.canPost, isTrue);
      expect((await products.getAll()).single.fiscalSyncedAt, isNull);
    });

    test('with no products there is nothing to send', () async {
      final svc = FiscalSyncService(api: fakeFiscal([]), products: products, settings: settings);
      expect((await svc.check()).problems, isNotEmpty);
      await expectLater(svc.push(), throwsA(isA<FiscalException>()));
    });

    test('editing a product keeps the "sent to Fiscal" marker', () async {
      final id = await add('Perfume Oud');
      await products.markFiscalSynced([id]);
      final p = (await products.getById(id))!;
      expect(p.fiscalSyncedAt, isNotNull);
      await products.update(Product(
        id: id,
        name: 'Perfume Oud',
        category: 'Perfume',
        costPrice: 100,
        sellingPrice: 999, // price edited
        createdAt: p.createdAt,
        updatedAt: DateTime.now(),
        hsCode: '33030010',
        taxPercent: 15,
        fiscalSyncedAt: null, // the form passes the old value, but even null must not erase it
      ));
      final after = (await products.getById(id))!;
      expect(after.sellingPrice, 999);
      expect(after.hsCode, '33030010');
      expect(after.taxPercent, 15);
      expect(after.fiscalSyncedAt, isNotNull);
    });

    test('pull creates only the missing products and never re-sends their stock', () async {
      await add('Perfume Oud');
      final log = <http.Request>[];
      final fiscalItems = <Map<String, Object?>>[
        {'id': '1', 'code': 'AK-1', 'name': 'Perfume Oud', 'unitPrice': 2.5, 'isActive': true},
        {
          'id': '2',
          'code': 'SH-01',
          'name': 'Leather Shoes',
          'category': 'Shoes',
          'unitPrice': 115,
          'currency': 'USD',
          'hsCode': '64039900',
          'taxPercent': 15,
          'averageCost': 60,
          'lastCost': 62.5,
          'reorderLevel': 3,
          'onHand': 7,
          'trackStock': true,
          'isActive': true,
        },
      ];
      final svc = FiscalSyncService(api: fakeFiscal(log, items: fiscalItems), products: products, settings: settings);

      final offered = await svc.previewPull();
      expect(offered.map((e) => e.name), ['Leather Shoes']);

      expect(await svc.pull(offered), 1);
      final shoes = (await products.getAll()).firstWhere((p) => p.name == 'Leather Shoes');
      expect(shoes.category, 'Shoes');
      expect(shoes.sellingPrice, 11500);
      expect(shoes.costPrice, 6250); // last cost
      expect(shoes.quantityInStock, 7);
      expect(shoes.lowStockLevel, 3);
      expect(shoes.hsCode, '64039900');
      expect(shoes.taxPercent, 15);
      expect(shoes.fiscalSyncedAt, isNotNull); // so its stock is never pushed back as opening stock
      expect(await settings.get(SK.categories), contains('Shoes'));

      expect(await svc.previewPull(), isEmpty); // nothing more to bring in
    });
  });

  test('database upgrade 4 -> 5 adds the fiscal columns without touching existing products', () async {
    final dir = Directory.systemTemp.createTempSync('akery_mig5_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = p.join(dir.path, 'old.db');
    final old = await databaseFactoryFfi.openDatabase(path,
        options: OpenDatabaseOptions(
            version: 4,
            onCreate: (db, _) async {
              await db.execute('CREATE TABLE products(id INTEGER PRIMARY KEY, name TEXT, category TEXT)');
              await db.execute('CREATE TABLE users(id INTEGER PRIMARY KEY, name TEXT)');
              await db.insert('products', {'id': 1, 'name': 'Roll-on', 'category': 'Roll-on'});
            }));
    await old.close();

    final helper = DbHelper.forPath(path);
    addTearDown(helper.close);
    final db = await helper.database;
    final row = (await db.query('products')).single;
    expect(row['name'], 'Roll-on');
    expect(row.containsKey('hs_code'), isTrue);
    expect(row['tax_percent'], isNull);
    expect(row['fiscal_synced_at'], isNull);
    expect(await db.getVersion(), DbHelper.schemaVersion);
  });
}

void fiscalInventoryErrorTests() {
  group('FiscalApi inventory errors', () {
    test('404 on an Inventory call says the Fiscal server may be too old', () async {
      final api = FiscalApi(
        baseUrl: 'https://f.example.com',
        refreshToken: 'r',
        client: MockClient((r) async {
          if (r.url.path.endsWith('/auth/refresh')) return ok(loginJson());
          return http.Response('', 404);
        }),
      );
      await expectLater(
          api.items(),
          throwsA(isA<FiscalException>()
              .having((e) => e.code, 'code', 'INVENTORY_UNAVAILABLE')
              .having((e) => e.message, 'message', contains('older'))));
    });

    test('403 keeps the server\'s own reason', () async {
      final api = FiscalApi(
        baseUrl: 'https://f.example.com',
        refreshToken: 'r',
        client: MockClient((r) async {
          if (r.url.path.endsWith('/auth/refresh')) return ok(loginJson());
          return http.Response(jsonEncode({'title': 'You do not have permission to keep stock.', 'errorCode': 'FORBIDDEN'}), 403);
        }),
      );
      await expectLater(api.items(),
          throwsA(isA<FiscalException>().having((e) => e.message, 'message', 'You do not have permission to keep stock.')));
    });

    test('the roles Fiscal reports are read, so the screen can name them', () {
      final s = FiscalSession.fromJson(jsonDecode(loginJson()) as Map<String, dynamic>);
      expect(s.roles, ['ClientAdmin']);
      expect(s.canManageStock, isTrue);
      final viewer = FiscalSession.fromJson({
        'accessToken': 'a',
        'user': {'roles': ['Viewer']},
        'permissions': ['inventory.view'],
      });
      expect(viewer.canManageStock, isFalse);
      expect(viewer.canViewStock, isTrue);
      expect(viewer.roles, ['Viewer']);
    });
  });
}
