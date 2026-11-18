import 'package:flutter_test/flutter_test.dart';
import 'package:shop_tracker/services/report_file_service.dart';
import 'package:shop_tracker/services/report_formatter.dart';

ReportData sample({List<List<String>>? rows}) => ReportData(
      fileName: 'daily_sales',
      title: 'Daily Sales Report',
      shopName: 'Akery',
      period: '18 Nov 2026',
      generated: DateTime(2026, 11, 18, 21, 5),
      headers: ['Product', 'Qty', 'Total (\$)'],
      aligns: [ColAlign.left, ColAlign.right, ColAlign.right],
      rows: rows ??
          [
            ['Roll-on', '2', '10.00'],
            ['Perfume 50ml', '10', '250.00'],
          ],
      totals: [('Sales total (\$)', '260.00'), ('Number of sales', '2')],
    );

void main() {
  test('text report has header, aligned columns and totals', () {
    final t = ReportFormatter.toText(sample());
    final lines = t.split('\n');
    expect(lines[0], 'AKERY');
    expect(lines[1], 'DAILY SALES REPORT');
    expect(lines[2], 'Period:    18 Nov 2026');
    expect(lines[3], 'Generated: 18 Nov 2026, 21:05');
    // numbers are right-aligned: both rows end at the same column
    final r1 = lines.firstWhere((l) => l.startsWith('Roll-on'));
    final r2 = lines.firstWhere((l) => l.startsWith('Perfume 50ml'));
    expect(r1.length, r2.length);
    expect(r1.endsWith('10.00'), isTrue);
    expect(r2.endsWith('250.00'), isTrue);
    expect(t, contains('TOTALS'));
    expect(t, contains('Sales total (\$)'));
    expect(t, contains('260.00'));
  });

  test('empty report says no records', () {
    expect(ReportFormatter.toText(sample(rows: [])), contains('(no records)'));
  });

  test('csv escapes commas and quotes', () {
    final csv = ReportFormatter.toCsv(sample(rows: [
      ['Soap, "big"', '1', '5.00'],
    ]));
    expect(csv.split('\n').first, 'Product,Qty,Total (\$)');
    expect(csv, contains('"Soap, ""big""",1,5.00'));
    expect(csv, contains('Sales total (\$),260.00'));
  });

  test('file path is reports/YYYY/MM/name_yyyyMMdd_HHmm.ext', () {
    expect(ReportFileService.relativePath('daily_sales', DateTime(2026, 11, 8, 9, 5)),
        'reports/2026/11/daily_sales_20261108_0905.txt');
    expect(
        ReportFileService.relativePath('stock_list', DateTime(2027, 1, 2, 23, 59), ext: 'csv'),
        'reports/2027/01/stock_list_20270102_2359.csv');
  });
}
