import '../core/constants.dart';

class AppUser {
  final int? id;
  final String name;
  final String email;

  /// Short name to log in with (e.g. "inno"). Optional; the email always works too.
  final String? username;
  final UserRole role;
  final bool active;
  final DateTime createdAt;

  const AppUser({
    this.id,
    required this.name,
    required this.email,
    this.username,
    required this.role,
    this.active = true,
    required this.createdAt,
  });

  bool get isOwner => role == UserRole.owner;

  /// Back office: manage products, stock, customers, reports, staff, settings.
  bool get canManageStock => isOwner;
  bool get canManageStaff => isOwner;

  /// Front office: everyone can sell.
  bool get canSell => true;

  AppUser withUsername(String? value) => AppUser(
        id: id,
        name: name,
        email: email,
        username: value,
        role: role,
        active: active,
        createdAt: createdAt,
      );

  factory AppUser.fromMap(Map<String, Object?> m) => AppUser(
        id: m['id'] as int?,
        name: m['name'] as String,
        email: m['email'] as String,
        username: m['username'] as String?,
        role: enumByName(UserRole.values, m['role'] as String?) ?? UserRole.staff,
        active: (m['active'] as int? ?? 1) == 1,
        createdAt: DateTime.parse(m['created_at'] as String),
      );
}
