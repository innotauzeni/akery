import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shop_tracker/core/constants.dart';
import 'package:shop_tracker/core/db_helper.dart';
import 'package:shop_tracker/data/customer_repository.dart';
import 'package:shop_tracker/data/product_image_repository.dart';
import 'package:shop_tracker/data/product_repository.dart';
import 'package:shop_tracker/data/sale_repository.dart';
import 'package:shop_tracker/data/settings_repository.dart';
import 'package:shop_tracker/data/user_repository.dart';
import 'package:shop_tracker/models/product.dart';
import 'package:shop_tracker/services/auth_service.dart';
import 'package:shop_tracker/services/csv_import_service.dart';
import 'package:shop_tracker/services/fiscal_sync.dart';
import 'package:shop_tracker/services/product_photo_service.dart';
import 'package:shop_tracker/widgets/product_thumb.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// a 1x1 PNG, standing in for a photo
final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory dir;
  late DbHelper helper;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('akery_uai_');
    helper = DbHelper.forPath(p.join(dir.path, 'u.db'));
    await helper.database;
  });

  tearDown(() async {
    await helper.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  AuthService auth() => AuthService(users: UserRepository(helper), settings: SettingsRepository(helper));

  // ───────────────────────── username login ─────────────────────────
  group('username login', () {
    test('log in with the short username (any capitals) or with the email', () async {
      await auth().registerOwner(
          name: 'Inno Tauzeni', shopName: 'Akery', email: 'owner@example.com', password: 'test-pass-1', username: 'Inno');

      for (final id in ['Inno', 'inno', 'INNO', ' inno ', 'owner@example.com', 'OWNER@example.com']) {
        final u = await auth().login(id, 'test-pass-1');
        expect(u, isNotNull, reason: 'login as "$id"');
        expect(u!.username, 'Inno');
        expect(u.isOwner, isTrue);
      }
      expect(await auth().login('inno', 'wrong'), isNull);
      expect(await auth().login('nobody', 'test-pass-1'), isNull);
      expect(await auth().login('', 'test-pass-1'), isNull);
    });

    test('a username must be unique (ignoring capitals) and well formed', () async {
      await auth().registerOwner(
          name: 'Owner', shopName: 'S', email: 'a@example.com', password: 'secret1', username: 'inno');
      await expectLater(
          auth().addStaff(name: 'B', email: 'b@example.com', password: 'secret2', username: 'INNO'),
          throwsA(isA<StateError>().having((e) => e.message, 'message', contains('taken'))));
      await expectLater(
          auth().addStaff(name: 'B', email: 'b@example.com', password: 'secret2', username: 'a b'),
          throwsA(isA<StateError>()));
      await expectLater(
          auth().addStaff(name: 'B', email: 'b@example.com', password: 'secret2', username: 'bad@name'),
          throwsA(isA<StateError>()));
      // optional for staff, and staff can still use their email
      final staff = await auth().addStaff(name: 'Grace', email: 'grace@example.com', password: 'secret3');
      expect(staff.username, isNull);
      expect(await auth().login('grace@example.com', 'secret3'), isNotNull);
    });

    test('username rules', () {
      expect(AuthService.usernameError('inno'), isNull);
      expect(AuthService.usernameError('Sarah.M_1'), isNull);
      expect(AuthService.usernameError('ab'), isNotNull); // too short
      expect(AuthService.usernameError('a' * 21), isNotNull); // too long
      expect(AuthService.usernameError('has space'), isNotNull);
      expect(AuthService.usernameError('me@x.com'), isNotNull);
      expect(AuthService.usernameError('', required: false), isNull);
      expect(AuthService.usernameError(''), isNotNull);
    });

    test('a person can set, change and clear their username, and change their password', () async {
      final me = await auth().registerOwner(
          name: 'Sarah', shopName: 'S', email: 's@example.com', password: 'first-pass');
      expect(me.username, isNull);

      await auth().changeUsername(me.id!, 'sarah');
      expect((await auth().login('SARAH', 'first-pass'))!.username, 'sarah');

      await auth().changeUsername(me.id!, '');
      expect(await auth().login('sarah', 'first-pass'), isNull);
      expect(await auth().login('s@example.com', 'first-pass'), isNotNull);

      await expectLater(auth().changePassword(me.id!, 'WRONG', 'newpass1'), throwsA(isA<StateError>()));
      await expectLater(auth().changePassword(me.id!, 'first-pass', '123'), throwsA(isA<StateError>()));
      await auth().changePassword(me.id!, 'first-pass', 'newpass1');
      expect(await auth().login('s@example.com', 'first-pass'), isNull);
      expect(await auth().login('s@example.com', 'newpass1'), isNotNull);
    });

    test('upgrading from v5: existing people get a username from their first name', () async {
      final path = p.join(dir.path, 'v5.db');
      final old = await databaseFactoryFfi.openDatabase(path,
          options: OpenDatabaseOptions(
              version: 5,
              onCreate: (db, _) async {
                await db.execute('CREATE TABLE users(id INTEGER PRIMARY KEY, name TEXT, email TEXT)');
                await db.execute('CREATE TABLE products(id INTEGER PRIMARY KEY, name TEXT)');
                for (final n in ['Inno Tauzeni', 'Grace Moyo', 'Inno Second', 'Al', '  ']) {
                  await db.insert('users', {'name': n, 'email': '$n@x.com'});
                }
              }));
      await old.close();

      final h = DbHelper.forPath(path);
      addTearDown(h.close);
      final db = await h.database;
      final names = {
        for (final r in await db.query('users', orderBy: 'id')) r['name'] as String: r['username'] as String?
      };
      expect(names['Inno Tauzeni'], 'inno');
      expect(names['Grace Moyo'], 'grace');
      expect(names['Inno Second'], isNull); // "inno" is already taken
      expect(names['Al'], isNull); // too short to be a username
      // and the database now refuses a duplicate username
      await expectLater(db.update('users', {'username': 'INNO'}, where: 'name = ?', whereArgs: ['Grace Moyo']),
          throwsA(anything));
    });
  });

  // ───────────────────────── units & packs ─────────────────────────
  group('units and packs', () {
    test('cost of one item from the cost of a pack, and stock shown as packs', () {
      expect(Product.costEach(9600, 12), 800); // a case of 12 at 96.00 = 8.00 each
      expect(Product.costEach(1000, 12), 83); // 10.00 / 12 = 83.33 -> nearest cent
      expect(Product.costEach(500, 1), 500);

      final perfume = Product(
        id: 1,
        name: 'Perfume',
        category: 'Perfume',
        costPrice: 800,
        sellingPrice: 1500,
        quantityInStock: 112,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
        unit: 'bottle',
        packName: 'case',
        packSize: 12,
        packCost: 9600,
      );
      expect(perfume.hasPack, isTrue);
      expect(perfume.packDescription, 'Case of 12');
      expect(perfume.stockAsPacks(), '9 cases + 4 bottles');
      expect(perfume.stockAsPacks(108), '9 cases');
      expect(perfume.stockAsPacks(12), '1 case');
      expect(perfume.stockAsPacks(5), '5 bottles'); // no "0 cases"
      expect(perfume.stockAsPacks(13), '1 case + 1 bottle');

      final plain = Product(
          name: 'Soap', category: 'Other', costPrice: 100, sellingPrice: 200, quantityInStock: 7,
          createdAt: DateTime(2026), updatedAt: DateTime(2026));
      expect(plain.hasPack, isFalse);
      expect(plain.unit, 'each');
      expect(plain.stockAsPacks(), '7 each');
    });

    test('unit and pack fields are saved and read back', () async {
      final repo = ProductRepository(helper);
      final id = await repo.insert(Product(
        name: 'Perfume',
        category: 'Perfume',
        costPrice: 800,
        sellingPrice: 1500,
        quantityInStock: 108,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        unit: 'bottle',
        packName: 'case',
        packSize: 12,
        packCost: 9600,
      ));
      final got = (await repo.getById(id))!;
      expect((got.unit, got.packName, got.packSize, got.packCost), ('bottle', 'case', 12, 9600));
      expect(got.quantityInStock, 108); // stock is always in single items
    });

    test('stock entry by the pack: 9 cases at 96.00 a case = 108 items at 8.00 each', () async {
      final repo = ProductRepository(helper);
      final id = await repo.insert(Product(
        name: 'Perfume', category: 'Perfume', costPrice: 0, sellingPrice: 1500,
        createdAt: DateTime.now(), updatedAt: DateTime.now(),
        unit: 'bottle', packName: 'case', packSize: 12,
      ));
      await repo.receiveStock([StockEntryLine(id, 9 * 12, Product.costEach(9600, 12), packCost: 9600)],
          note: 'Supplier');
      final got = (await repo.getById(id))!;
      expect(got.quantityInStock, 108);
      expect(got.costPrice, 800);
      expect(got.packCost, 9600);
    });

    test('CSV: a pack cost alone gives the cost of each item; re-importing without pack columns keeps the pack',
        () async {
      final importer = CsvImportService(
          products: ProductRepository(helper),
          customers: CustomerRepository(helper),
          sales: SaleRepository(helper),
          settings: SettingsRepository(helper));
      final r = await importer.importProducts(
          'name,price,qty,unit,pack_name,pack_size,pack_cost\nPerfume,15,24,bottle,case,12,96.00\nSoap,2,5,,,,\n');
      expect(r.errors, isEmpty);
      final repo = ProductRepository(helper);
      var perfume = (await repo.getAll()).firstWhere((x) => x.name == 'Perfume');
      expect(perfume.costPrice, 800);
      expect(perfume.packSize, 12);
      expect(perfume.packName, 'case');
      expect(perfume.packCost, 9600);
      expect(perfume.unit, 'bottle');
      expect(perfume.quantityInStock, 24);
      final soap = (await repo.getAll()).firstWhere((x) => x.name == 'Soap');
      expect(soap.hasPack, isFalse);
      expect(soap.unit, 'each');

      // a later file without those columns must not wipe the pack
      await importer.importProducts('name,price\nPerfume,16\n');
      perfume = (await repo.getAll()).firstWhere((x) => x.name == 'Perfume');
      expect(perfume.sellingPrice, 1600);
      expect(perfume.packSize, 12);
      expect(perfume.packCost, 9600);
      expect(perfume.unit, 'bottle');

      final bad = await importer.importProducts('name,pack_size\nBroken,abc\n');
      expect(bad.skipped, 1);
      expect(bad.errors.single, contains('pack_size'));
    });

    test('Fiscal rows carry the unit', () {
      final row = FiscalMapper.rows([
        Product(id: 1, name: 'Perfume', category: 'P', costPrice: 800, sellingPrice: 1500,
            createdAt: DateTime(2026), updatedAt: DateTime(2026), unit: 'bottle'),
      ]).single;
      expect(row['unit'], 'bottle');
    });
  });

  // ───────────────────────── photos ─────────────────────────
  group('product photos', () {
    Future<int> addProduct() => ProductRepository(helper).insert(Product(
        name: 'Soap', category: 'Other', costPrice: 100, sellingPrice: 200,
        createdAt: DateTime.now(), updatedAt: DateTime.now()));

    test('a photo is stored, replaced and removed', () async {
      final images = ProductImageRepository(helper);
      final id = await addProduct();
      expect(await images.get(id), isNull);

      await images.set(id, Uint8List.fromList(_png));
      expect(await images.get(id), _png);
      expect(await images.idsWithPhoto(), {id});

      final other = Uint8List.fromList([1, 2, 3, 4]);
      await images.set(id, other); // replaces, never duplicates
      expect(await images.get(id), other);
      expect((await images.idsWithPhoto()).length, 1);

      await images.remove(id);
      expect(await images.get(id), isNull);
    });

    test('deleting a product removes its photo too', () async {
      final images = ProductImageRepository(helper);
      final id = await addProduct();
      await images.set(id, Uint8List.fromList(_png));
      await ProductRepository(helper).delete(id);
      expect(await images.get(id), isNull);
      final db = await helper.database;
      expect(await db.query(T.productImages), isEmpty);
    });

    test('the product list query never touches photo data', () async {
      final id = await addProduct();
      await ProductImageRepository(helper).set(id, Uint8List.fromList(List.filled(50000, 7)));
      final db = await helper.database;
      final cols = (await db.query(T.products)).single.keys;
      expect(cols, isNot(contains('image')));
      expect((await ProductRepository(helper).getAll()).single.name, 'Soap');
    });

    test('a photo is kept in a full backup file', () async {
      final id = await addProduct();
      await ProductImageRepository(helper).set(id, Uint8List.fromList(_png));
      await helper.close();
      // the backup is a copy of the database file: open the copy and the photo is there
      final copy = File(p.join(dir.path, 'copy.db'))..writeAsBytesSync(File(await helper.path).readAsBytesSync());
      final h2 = DbHelper.forPath(copy.path);
      addTearDown(h2.close);
      expect(await ProductImageRepository(h2).get(id), _png);
    });

    test('photos that are still too large after shrinking are refused with a clear message', () {
      expect(ProductPhotoService.checkSize(Uint8List(50 * 1024)).length, 50 * 1024);
      expect(() => ProductPhotoService.checkSize(Uint8List(400 * 1024)),
          throwsA(isA<PhotoTooLargeException>().having((e) => e.message, 'message', contains('too large'))));
    });

    testWidgets('the thumbnail draws a photo or a placeholder at any size without overflow', (t) async {
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Row(children: [
            ThumbBox(bytes: Uint8List.fromList(_png), size: 56),
            const ThumbBox(size: 56, label: 'Soap'),
            const ThumbBox(size: 24),
          ]),
        ),
      ));
      await t.pump();
      expect(t.takeException(), isNull);
      expect(find.text('S'), findsOneWidget); // placeholder shows the first letter
      final img = t.widget<Image>(find.byType(Image));
      expect((img.image as ResizeImage).width, greaterThan(0)); // decoded at thumbnail size
    });
  });
}
