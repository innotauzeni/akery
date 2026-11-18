import 'package:flutter_test/flutter_test.dart';
import 'package:shop_tracker/core/date_range.dart';

void main() {
  final wed = DateTime(2026, 11, 18, 15, 30); // a Wednesday

  test('today spans midnight to midnight', () {
    final s = spanFor(Period.today, wed);
    expect(s.from, DateTime(2026, 11, 18));
    expect(s.to, DateTime(2026, 11, 19));
  });

  test('week runs Monday to next Monday', () {
    final s = spanFor(Period.week, wed);
    expect(s.from, DateTime(2026, 11, 16));
    expect(s.to, DateTime(2026, 11, 23));
    // a Sunday still belongs to the week that started on the Monday before
    final sun = spanFor(Period.week, DateTime(2026, 11, 22));
    expect(sun.from, DateTime(2026, 11, 16));
  });

  test('month handles year rollover', () {
    final s = spanFor(Period.month, DateTime(2026, 12, 10));
    expect(s.from, DateTime(2026, 12, 1));
    expect(s.to, DateTime(2027, 1, 1));
  });

  test('week can start in the previous month', () {
    final s = spanFor(Period.week, DateTime(2026, 12, 2)); // Wednesday
    expect(s.from, DateTime(2026, 11, 30));
    expect(s.to, DateTime(2026, 12, 7));
  });

  test("previous period is yesterday, last week, last month", () {
    expect(previousSpanFor(Period.today, wed).from, DateTime(2026, 11, 17));
    expect(previousSpanFor(Period.today, wed).to, DateTime(2026, 11, 18));
    expect(previousSpanFor(Period.week, wed).from, DateTime(2026, 11, 9));
    expect(previousSpanFor(Period.week, wed).to, DateTime(2026, 11, 16));
    final jan = previousSpanFor(Period.month, DateTime(2027, 1, 15));
    expect(jan.from, DateTime(2026, 12, 1));
    expect(jan.to, DateTime(2027, 1, 1));
  });

  test("percent change handles zero and negative", () {
    expect(percentChange(150, 100), 50);
    expect(percentChange(50, 100), -50);
    expect(percentChange(100, 0), isNull);
  });
}
