import '../models/sale_item.dart';
import 'constants.dart';

/// Pure business logic (no DB) so it can be unit-tested.
class Calc {
  static int saleTotal(List<SaleItem> items) =>
      items.fold(0, (s, i) => s + i.unitPrice * i.quantity);

  /// Gross profit of items = sum((unit_price - unit_cost) * qty).
  static int itemsProfit(List<SaleItem> items) =>
      items.fold(0, (s, i) => s + (i.unitPrice - i.unitCost) * i.quantity);

  /// Profit for a period = gross profit - expenses.
  static int netProfit({required int grossProfit, required int expenses}) =>
      grossProfit - expenses;

  static int balance(int total, int paid) => (total - paid).clamp(0, total);

  static PaymentType paymentType(int total, int paid) {
    if (paid >= total) return PaymentType.cash;
    if (paid <= 0) return PaymentType.credit;
    return PaymentType.partial;
  }

  /// paid / owing / overdue. Overdue = balance > 0 and due date has passed.
  static SaleStatus status({
    required int balanceDue,
    DateTime? dueDate,
    DateTime? now,
  }) {
    if (balanceDue <= 0) return SaleStatus.paid;
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    if (dueDate != null &&
        today.isAfter(DateTime(dueDate.year, dueDate.month, dueDate.day))) {
      return SaleStatus.overdue;
    }
    return SaleStatus.owing;
  }

  /// Splits [amount] across sales balances in order (oldest first).
  /// Returns how much goes to each balance; never more than a balance.
  static List<int> allocate(List<int> balances, int amount) {
    var left = amount;
    final out = <int>[];
    for (final b in balances) {
      final take = left < b ? left : b;
      out.add(take < 0 ? 0 : take);
      left -= take < 0 ? 0 : take;
    }
    return out;
  }
}
