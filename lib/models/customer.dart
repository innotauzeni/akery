class Customer {
  final int? id;
  final String name;
  final String? phone; // with country code
  final String? whatsappNumber; // defaults to phone
  final String? email;
  final String? notes;
  final DateTime createdAt;

  const Customer({
    this.id,
    required this.name,
    this.phone,
    this.whatsappNumber,
    this.email,
    this.notes,
    required this.createdAt,
  });

  String? get effectiveWhatsapp =>
      (whatsappNumber == null || whatsappNumber!.isEmpty) ? phone : whatsappNumber;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'phone': phone,
        'whatsapp_number': whatsappNumber ?? phone,
        'email': email,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
      };

  factory Customer.fromMap(Map<String, Object?> m) => Customer(
        id: m['id'] as int?,
        name: m['name'] as String,
        phone: m['phone'] as String?,
        whatsappNumber: m['whatsapp_number'] as String?,
        email: m['email'] as String?,
        notes: m['notes'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
      );
}
