import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shop_tracker/core/theme.dart';
import 'package:shop_tracker/providers/dashboard_providers.dart';
import 'package:shop_tracker/screens/auth/login_screen.dart';
import 'package:shop_tracker/widgets/dashboard_charts.dart';

Future<void> pumpAt(WidgetTester t, Size size, Widget child) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(child: MaterialApp(theme: buildTheme(), home: child)));
  await t.pump();
}

void main() {
  const sizes = {
    'small phone': Size(320, 568),
    'normal phone': Size(390, 844),
    'tablet': Size(900, 1200),
  };

  for (final e in sizes.entries) {
    testWidgets('login fits a ${e.key} with no overflow, no card and no "Welcome back"', (t) async {
      await pumpAt(t, e.value, const LoginScreen());
      expect(tester(t), isNull); // no exception thrown while laying out
      expect(find.text('Welcome back'), findsNothing);
      expect(find.byType(Card), findsNothing);
      expect(find.text('Log in'), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(2));
    });

    testWidgets('charts render on a ${e.key}', (t) async {
      final today = DateTime.now();
      final bars = [
        for (var i = 6; i >= 0; i--)
          DayBar(DateTime(today.year, today.month, today.day - i), i == 0 ? 123456 : i * 1500),
      ];
      await pumpAt(
        t,
        e.value,
        Scaffold(
          body: ListView(padding: const EdgeInsets.all(16), children: [
            SalesBarChart(bars: bars),
            const SizedBox(height: 16),
            const StockHealthBar(healthy: 20, low: 3, out: 1),
          ]),
        ),
      );
      expect(tester(t), isNull);
      await t.tapAt(Offset(e.value.width / 2, 120)); // tap a bar: must not throw
      await t.pump();
      expect(tester(t), isNull);
      expect(find.text('In stock  20'), findsOneWidget);
    });
  }

  test('compact money labels', () {
    expect(compactMoney(95000), r'$950');
    expect(compactMoney(123456), r'$1.2k');
    expect(compactMoney(1500000), r'$15k');
  });
}

/// Returns any exception caught by the framework during the last frame.
Object? tester(WidgetTester t) => t.takeException();
