import 'package:flutter_test/flutter_test.dart';
import 'package:shop_tracker/core/constants.dart';
import 'package:shop_tracker/models/customer.dart';
import 'package:shop_tracker/models/sale.dart';
import 'package:shop_tracker/services/notification_service.dart';
import 'package:shop_tracker/services/reminder_service.dart';

Sale sale(int id, DateTime date, int balance, DateTime? due) => Sale(
      id: id,
      date: date,
      totalAmount: 5000,
      amountPaid: 5000 - balance,
      balanceDue: balance,
      paymentType: PaymentType.credit,
      dueDate: due,
      status: SaleStatus.owing,
    );

void main() {
  final customer = Customer(id: 1, name: 'Tendai', createdAt: DateTime(2026));

  test('template placeholders are all replaced', () {
    final m = ReminderService.render(defaultReminderTemplate,
        name: 'Tendai',
        amount: r'$25.00',
        date: '2 Nov 2026',
        dueDate: '16 Nov 2026',
        shopName: 'Akery');
    expect(m, contains('Hi Tendai'));
    expect(m, contains(r'balance of $25.00'));
    expect(m, contains('bought on 2 Nov 2026'));
    expect(m, contains('due on 16 Nov 2026'));
    expect(m, contains('Akery'));
    expect(m, isNot(contains('{')));
  });

  test('compose totals all unpaid sales, uses oldest date and earliest due date', () {
    final d = ReminderService.compose(
      template: defaultReminderTemplate,
      shopName: 'Akery',
      customer: customer,
      sales: [
        sale(2, DateTime(2026, 11, 10), 1000, DateTime(2026, 11, 24)),
        sale(1, DateTime(2026, 11, 2), 2000, DateTime(2026, 11, 16)),
        sale(3, DateTime(2026, 11, 1), 0, null), // fully paid: ignored
      ],
    );
    expect(d.totalOwing, 3000);
    expect(d.saleId, 1);
    expect(d.message, contains(r'$30.00'));
    expect(d.message, contains('2 Nov 2026'));
    expect(d.message, contains('16 Nov 2026'));
  });

  test('owner notification text', () {
    expect(NotificationService.overdueText(1), '1 customer is overdue – tap to remind');
    expect(NotificationService.overdueText(3), '3 customers are overdue – tap to remind');
  });
}
