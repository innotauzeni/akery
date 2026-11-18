class Payment {
  final int? id;
  final int saleId;
  final int? customerId;
  final int amount; // cents
  final DateTime date;
  final String method; // cash / EcoCash / bank / other
  final bool synced;

  const Payment({
    this.id,
    required this.saleId,
    this.customerId,
    required this.amount,
    required this.date,
    this.method = 'cash',
    this.synced = false,
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'sale_id': saleId,
        'customer_id': customerId,
        'amount': amount,
        'date': date.toIso8601String(),
        'method': method,
        'synced': synced ? 1 : 0,
      };

  factory Payment.fromMap(Map<String, Object?> m) => Payment(
        id: m['id'] as int?,
        saleId: m['sale_id'] as int,
        customerId: m['customer_id'] as int?,
        amount: m['amount'] as int,
        date: DateTime.parse(m['date'] as String),
        method: m['method'] as String,
        synced: (m['synced'] as int? ?? 0) == 1,
      );
}
