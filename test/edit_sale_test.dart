import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shop_tracker/core/constants.dart';
import 'package:shop_tracker/core/db_helper.dart';
import 'package:shop_tracker/data/customer_repository.dart';
import 'package:shop_tracker/data/payment_repository.dart';
import 'package:shop_tracker/data/product_repository.dart';
import 'package:shop_tracker/data/reminder_log_repository.dart';
import 'package:shop_tracker/data/sale_repository.dart';
import 'package:shop_tracker/models/customer.dart';
import 'package:shop_tracker/models/product.dart';
import 'package:shop_tracker/models/sale.dart';
import 'package:shop_tracker/models/sale_item.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory dir;
  late DbHelper helper;
  late ProductRepository products;
  late SaleRepository sales;
  late PaymentRepository payments;
  late int roll, foam, buyer;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('akery_edit_');
    helper = DbHelper.forPath(p.join(dir.path, 'e.db'));
    products = ProductRepository(helper);
    sales = SaleRepository(helper);
    payments = PaymentRepository(helper);
    final now = DateTime.now();
    Future<int> prod(String n) => products.insert(Product(
        name: n, category: 'Other', costPrice: 100, sellingPrice: 200, quantityInStock: 20, createdAt: now, updatedAt: now));
    roll = await prod('Roll-on');
    foam = await prod('Foam bath');
    buyer = await CustomerRepository(helper).insert(Customer(name: 'Tendai', createdAt: now));
  });

  tearDown(() async {
    await helper.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  SaleItem item(int pid, int q, [int price = 200]) => SaleItem(productId: pid, quantity: q, unitPrice: price, unitCost: 100);

  /// A sale of 5 roll-ons (10.00) with [paid] received.
  Future<int> sell({int paid = 0}) => sales.createSale(
        Sale(
            customerId: buyer,
            date: DateTime.now(),
            totalAmount: 1000,
            amountPaid: paid,
            balanceDue: 1000 - paid,
            paymentType: paid == 0 ? PaymentType.credit : PaymentType.partial,
            dueDate: DateTime.now().add(const Duration(days: 14)),
            status: paid >= 1000 ? SaleStatus.paid : SaleStatus.owing),
        [item(roll, 5)],
      );

  Future<int> stock(int id) async => (await products.getById(id))!.quantityInStock;

  test('cancelling a credit sale returns the stock and clears the debt', () async {
    final id = await sell(paid: 300);
    expect(await stock(roll), 15);
    await sales.delete(id);
    expect(await stock(roll), 20);
    expect(await sales.getById(id), isNull);
    expect(await payments.forSale(id), isEmpty);
    expect((await CustomerRepository(helper).withBalances()).single.totalOwing, 0);
  });

  test('a sale that already had a reminder sent can still be cancelled', () async {
    final id = await sell();
    final db = await helper.database;
    await db.insert(T.remindersLog, {
      'customer_id': buyer,
      'sale_id': id,
      'channel': 'sms',
      'message': 'hi',
      'sent_at': DateTime.now().toIso8601String(),
    });
    await sales.delete(id);
    expect(await sales.getById(id), isNull);
    expect((await ReminderLogRepository(helper).forCustomer(buyer)).length, 1, reason: 'the log stays');
  });

  test('editing moves only the difference in stock and recalculates the balance', () async {
    final id = await sell(paid: 300);
    final back = await sales.updateSale(id, items: [item(roll, 2), item(foam, 4, 250)], customerId: buyer);
    expect(back, 0);
    expect(await stock(roll), 18); // 3 returned
    expect(await stock(foam), 16);
    final s = (await sales.getById(id))!;
    expect(s.totalAmount, 1400);
    expect(s.amountPaid, 300);
    expect(s.balanceDue, 1100);
    expect((await sales.itemsFor(id)).length, 2);
  });

  test('a new total below what was paid gives money back and marks the sale paid', () async {
    final id = await sell(paid: 800);
    final back = await sales.updateSale(id, items: [item(roll, 1)], customerId: buyer);
    expect(back, 600);
    final s = (await sales.getById(id))!;
    expect(s.amountPaid, 200);
    expect(s.balanceDue, 0);
    expect(s.status, SaleStatus.paid);
    expect((await payments.forSale(id)).fold<int>(0, (a, x) => a + x.amount), 200);
  });

  test('old items keep their original cost after the price changes', () async {
    final id = await sell();
    final db = await helper.database;
    await db.update(T.products, {'cost_price': 180}, where: 'id = ?', whereArgs: [roll]);
    await sales.updateSale(id, items: [item(roll, 3)], customerId: buyer);
    expect((await sales.itemsFor(id)).single.unitCost, 100);
  });

  test('not enough stock changes nothing unless overridden', () async {
    final id = await sell();
    await expectLater(sales.updateSale(id, items: [item(roll, 50)], customerId: buyer),
        throwsA(isA<InsufficientStockException>()));
    expect(await stock(roll), 15);
    expect((await sales.itemsFor(id)).single.quantity, 5);
    await sales.updateSale(id, items: [item(roll, 50)], customerId: buyer, allowOversell: true);
    expect((await sales.itemsFor(id)).single.quantity, 50);
  });

  test('a balance needs a customer, and an edit needs at least one item', () async {
    final id = await sell();
    await expectLater(sales.updateSale(id, items: [item(roll, 5)]), throwsArgumentError);
    await expectLater(sales.updateSale(id, items: [], customerId: buyer), throwsArgumentError);
    expect(await stock(roll), 15);
  });
}
