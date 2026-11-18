import 'package:intl/intl.dart';

enum ColAlign { left, right }

/// Everything needed to print one report (screen, .txt and .csv all use this).
class ReportData {
  final String fileName; // e.g. daily_sales
  final String title; // e.g. Daily Sales Report
  final String shopName;
  final String period; // e.g. "18 Nov 2026"
  final DateTime generated;
  final List<String> headers;
  final List<ColAlign> aligns;
  final List<List<String>> rows;
  final List<(String, String)> totals; // label, value (shown at the bottom)

  const ReportData({
    required this.fileName,
    required this.title,
    required this.shopName,
    required this.period,
    required this.generated,
    required this.headers,
    required this.aligns,
    required this.rows,
    this.totals = const [],
  });
}

/// Money for reports: plain number with 2 decimals (symbol goes in headers).
String reportMoney(int cents) => (cents / 100).toStringAsFixed(2);

class ReportFormatter {
  /// Plain text with aligned columns, header block and totals at the bottom.
  static String toText(ReportData d) {
    final n = d.headers.length;
    final widths = List<int>.generate(n, (c) {
      var w = d.headers[c].length;
      for (final r in d.rows) {
        if (r[c].length > w) w = r[c].length;
      }
      return w;
    });

    String pad(String s, int c) =>
        d.aligns[c] == ColAlign.right ? s.padLeft(widths[c]) : s.padRight(widths[c]);
    String line(List<String> cells) =>
        [for (var c = 0; c < n; c++) pad(cells[c], c)].join('  ').trimRight();

    final tableWidth = widths.fold<int>(0, (s, w) => s + w) + 2 * (n - 1);
    final title = d.title.toUpperCase();
    final width = [tableWidth, title.length, d.shopName.length, 30].reduce((a, b) => a > b ? a : b);
    final thick = '=' * width;
    final thin = '-' * width;

    final b = StringBuffer()
      ..writeln(d.shopName.toUpperCase())
      ..writeln(title)
      ..writeln('Period:    ${d.period}')
      ..writeln('Generated: ${DateFormat('d MMM y, HH:mm').format(d.generated)}')
      ..writeln(thick)
      ..writeln(line(d.headers))
      ..writeln(thin);
    if (d.rows.isEmpty) {
      b.writeln('(no records)');
    } else {
      for (final r in d.rows) {
        b.writeln(line(r));
      }
    }
    if (d.totals.isNotEmpty) {
      b.writeln(thin);
      b.writeln('TOTALS');
      final lw = d.totals.fold<int>(0, (s, t) => t.$1.length > s ? t.$1.length : s);
      final vw = d.totals.fold<int>(0, (s, t) => t.$2.length > s ? t.$2.length : s);
      for (final t in d.totals) {
        b.writeln('${t.$1.padRight(lw)}  ${t.$2.padLeft(vw)}');
      }
    }
    b.writeln(thick);
    return b.toString();
  }

  /// CSV for spreadsheets / accounting import.
  static String toCsv(ReportData d) {
    String esc(String s) =>
        (s.contains(',') || s.contains('"') || s.contains('\n'))
            ? '"${s.replaceAll('"', '""')}"'
            : s;
    String row(List<String> cells) => cells.map(esc).join(',');
    final b = StringBuffer()
      ..writeln(row(d.headers))
      ..writeAll(d.rows.map(row), '\n');
    if (d.rows.isNotEmpty) b.writeln();
    if (d.totals.isNotEmpty) {
      b.writeln();
      for (final t in d.totals) {
        b.writeln(row([t.$1, t.$2]));
      }
    }
    return b.toString();
  }
}
