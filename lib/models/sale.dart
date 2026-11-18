import '../core/constants.dart';

class Sale {
  final int? id;
  final int? customerId; // null for walk-in cash
  final DateTime date;
  final int totalAmount;
  final int amountPaid;
  final int balanceDue;
  final PaymentType paymentType;
  final DateTime? dueDate;
  final SaleStatus status;
  final bool synced;

  /// 'sale' = a normal sale. 'opening' = a balance brought forward when a customer
  /// list was imported (not counted in sales, profit or stock).
  final String kind;

  bool get isOpening => kind == 'opening';

  const Sale({
    this.id,
    this.customerId,
    required this.date,
    required this.totalAmount,
    required this.amountPaid,
    required this.balanceDue,
    required this.paymentType,
    this.dueDate,
    required this.status,
    this.synced = false,
    this.kind = 'sale',
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'customer_id': customerId,
        'date': date.toIso8601String(),
        'total_amount': totalAmount,
        'amount_paid': amountPaid,
        'balance_due': balanceDue,
        'payment_type': paymentType.name,
        'due_date': dueDate?.toIso8601String(),
        'status': status.name,
        'synced': synced ? 1 : 0,
        'kind': kind,
      };

  factory Sale.fromMap(Map<String, Object?> m) => Sale(
        id: m['id'] as int?,
        customerId: m['customer_id'] as int?,
        date: DateTime.parse(m['date'] as String),
        totalAmount: m['total_amount'] as int,
        amountPaid: m['amount_paid'] as int,
        balanceDue: m['balance_due'] as int,
        paymentType:
            enumByName(PaymentType.values, m['payment_type'] as String?) ?? PaymentType.cash,
        dueDate: m['due_date'] == null ? null : DateTime.parse(m['due_date'] as String),
        status: enumByName(SaleStatus.values, m['status'] as String?) ?? SaleStatus.paid,
        synced: (m['synced'] as int? ?? 0) == 1,
        kind: (m['kind'] as String?) ?? 'sale',
      );
}
