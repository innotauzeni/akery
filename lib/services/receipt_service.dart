import 'package:intl/intl.dart';

import '../core/currency.dart';

class ReceiptLine {
  final String name;
  final int qty;
  final int unitPrice; // cents
  const ReceiptLine(this.name, this.qty, this.unitPrice);
  int get total => qty * unitPrice;
}

/// Builds the plain-text receipt that is sent by WhatsApp / SMS / email.
class ReceiptService {
  static String buildText({
    required String shopName,
    required int saleId,
    required DateTime date,
    String? customerName,
    required List<ReceiptLine> lines,
    required int total,
    required int paid,
    required int balance,
    DateTime? dueDate,
  }) {
    final f = DateFormat('d MMM y');
    final b = StringBuffer()
      ..writeln(shopName)
      ..writeln('Receipt #$saleId')
      ..writeln('Date: ${DateFormat('d MMM y, HH:mm').format(date)}');
    if (customerName != null && customerName.isNotEmpty) {
      b.writeln('Customer: $customerName');
    }
    b.writeln('------------------');
    for (final l in lines) {
      b.writeln('${l.name} x${l.qty} = ${Money.format(l.total)}');
    }
    b
      ..writeln('------------------')
      ..writeln('Total: ${Money.format(total)}')
      ..writeln('Paid: ${Money.format(paid)}');
    if (balance > 0) {
      b.writeln('Balance due: ${Money.format(balance)}'
          '${dueDate == null ? '' : ' (by ${f.format(dueDate)})'}');
    }
    b.write('Thank you for shopping with us!');
    return b.toString();
  }
}
