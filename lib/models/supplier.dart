class Supplier {
  final int? id;
  final String name;
  final String? phone;
  final String? notes;
  final DateTime createdAt;

  const Supplier({this.id, required this.name, this.phone, this.notes, required this.createdAt});

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'phone': phone,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
      };

  factory Supplier.fromMap(Map<String, Object?> m) => Supplier(
        id: m['id'] as int?,
        name: m['name'] as String,
        phone: m['phone'] as String?,
        notes: m['notes'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
      );
}

/// Something bought from a supplier: the total, how much has been paid so far, and when the rest is due.
class SupplierBill {
  final int? id;
  final int supplierId;
  final DateTime date;
  final int total; // cents
  final int paid; // cents
  final DateTime? dueDate;
  final String? note;

  const SupplierBill({
    this.id,
    required this.supplierId,
    required this.date,
    required this.total,
    required this.paid,
    this.dueDate,
    this.note,
  });

  int get balance => total - paid;
  bool get isPaid => balance <= 0;

  /// Still owing and past the due date (the due day itself is not late).
  bool isOverdue([DateTime? now]) {
    final d = dueDate;
    if (isPaid || d == null) return false;
    final n = now ?? DateTime.now();
    return DateTime(n.year, n.month, n.day).isAfter(DateTime(d.year, d.month, d.day));
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'supplier_id': supplierId,
        'date': date.toIso8601String(),
        'total_amount': total,
        'amount_paid': paid,
        'due_date': dueDate?.toIso8601String(),
        'note': note,
      };

  factory SupplierBill.fromMap(Map<String, Object?> m) => SupplierBill(
        id: m['id'] as int?,
        supplierId: m['supplier_id'] as int,
        date: DateTime.parse(m['date'] as String),
        total: m['total_amount'] as int,
        paid: m['amount_paid'] as int,
        dueDate: m['due_date'] == null ? null : DateTime.parse(m['due_date'] as String),
        note: m['note'] as String?,
      );
}

class SupplierPayment {
  final int? id;
  final int billId;
  final int supplierId;
  final int amount; // cents
  final DateTime date;
  final String method;

  const SupplierPayment({
    this.id,
    required this.billId,
    required this.supplierId,
    required this.amount,
    required this.date,
    required this.method,
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'bill_id': billId,
        'supplier_id': supplierId,
        'amount': amount,
        'date': date.toIso8601String(),
        'method': method,
      };

  factory SupplierPayment.fromMap(Map<String, Object?> m) => SupplierPayment(
        id: m['id'] as int?,
        billId: m['bill_id'] as int,
        supplierId: m['supplier_id'] as int,
        amount: m['amount'] as int,
        date: DateTime.parse(m['date'] as String),
        method: m['method'] as String,
      );
}
