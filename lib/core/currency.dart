import 'package:intl/intl.dart';

/// Money helpers. Storage is integer cents; format only in the UI.
class Money {
  static String symbol = r'$';

  static String format(int cents, {String? symbolOverride}) {
    final s = symbolOverride ?? symbol;
    final f = NumberFormat('#,##0.00');
    final sign = cents < 0 ? '-' : '';
    return '$sign$s${f.format(cents.abs() / 100)}';
  }

  /// Parses user input like "12.50" or "12" into cents. Returns null if invalid.
  static int? parse(String input) {
    final cleaned = input.replaceAll(RegExp(r'[^0-9.]'), '');
    if (cleaned.isEmpty) return null;
    final d = double.tryParse(cleaned);
    if (d == null) return null;
    return (d * 100).round();
  }
}
