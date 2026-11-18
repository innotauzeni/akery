class Expense {
  final int? id;
  final String description;
  final int amount; // cents
  final DateTime date;
  final String? category;
  final bool synced;

  const Expense({
    this.id,
    required this.description,
    required this.amount,
    required this.date,
    this.category,
    this.synced = false,
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'description': description,
        'amount': amount,
        'date': date.toIso8601String(),
        'category': category,
        'synced': synced ? 1 : 0,
      };

  factory Expense.fromMap(Map<String, Object?> m) => Expense(
        id: m['id'] as int?,
        description: m['description'] as String,
        amount: m['amount'] as int,
        date: DateTime.parse(m['date'] as String),
        category: m['category'] as String?,
        synced: (m['synced'] as int? ?? 0) == 1,
      );
}
