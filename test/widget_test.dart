import 'package:flutter_test/flutter_test.dart';
import 'package:shop_tracker/core/calc.dart';
import 'package:shop_tracker/core/constants.dart';
import 'package:shop_tracker/core/currency.dart';
import 'package:shop_tracker/models/sale_item.dart';

void main() {
  paymentTests();
  test('profit = sum((price - cost) * qty); net subtracts expenses', () {
    const items = [
      SaleItem(productId: 1, quantity: 2, unitPrice: 1000, unitCost: 600),
      SaleItem(productId: 2, quantity: 1, unitPrice: 500, unitCost: 200),
    ];
    expect(Calc.saleTotal(items), 2500);
    expect(Calc.itemsProfit(items), 1100);
    expect(Calc.netProfit(grossProfit: 1100, expenses: 300), 800);
  });

  test('balance, payment type and status', () {
    expect(Calc.balance(1000, 400), 600);
    expect(Calc.paymentType(1000, 1000), PaymentType.cash);
    expect(Calc.paymentType(1000, 0), PaymentType.credit);
    expect(Calc.paymentType(1000, 400), PaymentType.partial);
    final due = DateTime(2026, 1, 10);
    expect(Calc.status(balanceDue: 0, dueDate: due), SaleStatus.paid);
    expect(Calc.status(balanceDue: 5, dueDate: due, now: DateTime(2026, 1, 10)),
        SaleStatus.owing);
    expect(Calc.status(balanceDue: 5, dueDate: due, now: DateTime(2026, 1, 11)),
        SaleStatus.overdue);
  });

  test('money parse/format uses cents', () {
    expect(Money.parse('12.50'), 1250);
    expect(Money.format(123456), r'$1,234.56');
  });
}

void paymentTests() {
  test('allocate spreads a payment oldest-first', () {
    expect(Calc.allocate([500, 300, 200], 600), [500, 100, 0]);
    expect(Calc.allocate([500, 300], 800), [500, 300]);
    expect(Calc.allocate([500, 300], 0), [0, 0]);
    expect(Calc.allocate([], 100), isEmpty);
  });
}
