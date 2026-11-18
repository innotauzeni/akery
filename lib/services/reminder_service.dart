import 'package:intl/intl.dart';

import '../core/currency.dart';
import '../models/customer.dart';
import '../models/sale.dart';

/// A ready-to-send reminder for one customer.
class ReminderDraft {
  final String message;
  final int totalOwing;
  final int? saleId; // oldest unpaid sale (for the log)
  const ReminderDraft(this.message, this.totalOwing, this.saleId);
}

class ReminderService {
  static final _fmt = DateFormat('d MMM y');

  /// Fills the placeholders: {name} {amount} {date} {due_date} {shop_name}.
  static String render(
    String template, {
    required String name,
    required String amount,
    required String date,
    required String dueDate,
    required String shopName,
  }) =>
      template
          .replaceAll('{name}', name)
          .replaceAll('{amount}', amount)
          .replaceAll('{date}', date)
          .replaceAll('{due_date}', dueDate)
          .replaceAll('{shop_name}', shopName);

  /// One message per customer: amount = everything they owe, date = their
  /// oldest unpaid purchase, due date = their earliest due date.
  static ReminderDraft compose({
    required String template,
    required String shopName,
    required Customer customer,
    required List<Sale> sales,
  }) {
    final unpaid = sales.where((s) => s.balanceDue > 0).toList();
    final owing = unpaid.fold<int>(0, (s, e) => s + e.balanceDue);
    Sale? oldest;
    DateTime? earliestDue;
    for (final s in unpaid) {
      if (oldest == null || s.date.isBefore(oldest.date)) oldest = s;
      if (s.dueDate != null && (earliestDue == null || s.dueDate!.isBefore(earliestDue))) {
        earliestDue = s.dueDate;
      }
    }
    final msg = render(
      template,
      name: customer.name,
      amount: Money.format(owing),
      date: oldest == null ? '' : _fmt.format(oldest.date),
      dueDate: earliestDue == null ? 'soon' : _fmt.format(earliestDue),
      shopName: shopName,
    );
    return ReminderDraft(msg, owing, oldest?.id);
  }
}
