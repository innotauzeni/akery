import 'package:flutter_test/flutter_test.dart';
import 'package:shop_tracker/services/receipt_service.dart';

void main() {
  test('receipt text shows lines, totals and balance with due date', () {
    final t = ReceiptService.buildText(
      shopName: 'Akery',
      saleId: 7,
      date: DateTime(2026, 11, 18, 14, 30),
      customerName: 'Tendai',
      lines: const [ReceiptLine('Roll-on', 2, 500), ReceiptLine('Perfume 50ml', 1, 2500)],
      total: 3500,
      paid: 1000,
      balance: 2500,
      dueDate: DateTime(2026, 12, 2),
    );
    expect(t, contains('Receipt #7'));
    expect(t, contains('Customer: Tendai'));
    expect(t, contains('Roll-on x2 = \$10.00'));
    expect(t, contains('Total: \$35.00'));
    expect(t, contains('Balance due: \$25.00 (by 2 Dec 2026)'));
  });

  test('fully paid receipt has no balance line', () {
    final t = ReceiptService.buildText(
      shopName: 'Akery',
      saleId: 1,
      date: DateTime(2026, 1, 1),
      lines: const [ReceiptLine('Foam bath', 1, 1000)],
      total: 1000,
      paid: 1000,
      balance: 0,
    );
    expect(t, isNot(contains('Balance due')));
  });
}
