import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shop_tracker/core/constants.dart';
import 'package:shop_tracker/core/theme.dart';
import 'package:shop_tracker/providers/inventory_providers.dart';
import 'package:shop_tracker/screens/products/product_form_screen.dart';

Future<void> open(WidgetTester t, Size size) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [categoriesProvider.overrideWith((ref) async => defaultCategories)],
    child: MaterialApp(theme: buildTheme(), home: const ProductFormScreen()),
  ));
  await t.pumpAndSettle();
}

Finder field(String label) => find.widgetWithText(TextFormField, label);

Future<void> scrollTo(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(f, 250, scrollable: find.byType(Scrollable).first);
  await t.ensureVisible(f); // bring it to a comfortable spot, away from the screen edge
  await t.pumpAndSettle();
}

void main() {
  otherUnitTests();
  suggestedPriceTests();
  for (final size in const [Size(320, 568), Size(390, 844), Size(900, 1200)]) {
    testWidgets('buying by the case: cost of each item is worked out (${size.width.toInt()}px wide)', (t) async {
      await open(t, size);
      expect(t.takeException(), isNull);

      // the pack questions are hidden until you say you buy in packs
      expect(find.text('I buy it in packs'), findsOneWidget);
      expect(find.textContaining('items in one'), findsNothing);

      await scrollTo(t, find.text('I buy it in packs'));
      await t.tap(find.text('I buy it in packs'));
      await t.pumpAndSettle();

      await scrollTo(t, find.textContaining('How many items in one case?'));
      expect(find.textContaining('How many items in one case?'), findsOneWidget);
      await t.enterText(field('How many items in one case?'), '12');
      await t.pump();
      await scrollTo(t, field('What one case costs you'));
      await t.enterText(field('What one case costs you'), '96');
      await t.pump();
      expect(find.textContaining('8.00 for each item'), findsOneWidget); // the plain-words hint

      // 96.00 / 12 = 8.00 each, filled in and locked: nobody has to divide by hand
      await scrollTo(t, field('Cost price (each)'));
      final each = t.widget<TextFormField>(field('Cost price (each)'));
      expect(each.controller!.text, '8.00');
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('a pack of 12 at 10.00 shows 0.83 each (nearest cent) and the stock can be counted in cases',
      (t) async {
    await open(t, const Size(390, 844));
    await scrollTo(t, find.text('I buy it in packs'));
    await t.tap(find.text('I buy it in packs'));
    await t.pumpAndSettle();
    await scrollTo(t, field('How many items in one case?'));
    await t.enterText(field('How many items in one case?'), '12');
    await t.enterText(field('What one case costs you'), '10');
    await t.pump();
    await scrollTo(t, field('Cost price (each)'));
    expect(t.widget<TextFormField>(field('Cost price (each)')).controller!.text, '0.83');

    // count what you have in cases: 9 cases = 108 items
    await scrollTo(t, find.text('Count in cases'));
    await t.tap(find.text('Count in cases'));
    await t.pumpAndSettle();
    await t.enterText(field('How many cases do you have now?'), '9');
    await t.pump();
    expect(find.textContaining('= 108 items in total'), findsOneWidget);
  });

  testWidgets('the photo area and unit choice are there, and no overflow on a small phone', (t) async {
    await open(t, const Size(320, 568));
    expect(find.text('Photo (optional)'), findsOneWidget);
    expect(find.text('Add photo'), findsOneWidget);
    await scrollTo(t, find.text('One item is counted in'));
    expect(find.text('Each'), findsOneWidget); // default unit
    expect(t.takeException(), isNull);
  });
}

void suggestedPriceTests() {
  testWidgets('a suggested selling price appears from the cost; tapping fills it and it can still be edited', (t) async {
    await open(t, const Size(390, 844));
    expect(find.text('Suggested selling price'), findsNothing); // no cost yet

    await scrollTo(t, field('Cost price (each)'));
    await t.enterText(field('Cost price (each)'), '1.00');
    await t.pump();
    await scrollTo(t, find.text('Suggested selling price'));
    expect(find.text('Suggested selling price'), findsOneWidget);
    expect(find.textContaining('31% profit'), findsOneWidget);

    await t.tap(find.textContaining('31% profit'));
    await t.pump();
    await t.scrollUntilVisible(field('Selling price (each)'), -250, scrollable: find.byType(Scrollable).first);
    final price = t.widget<TextFormField>(field('Selling price (each)')).controller!.text;
    expect(price, '1.45'); // 1.00 / 0.70 = 1.428 -> rounded up to 1.45

    await t.enterText(field('Selling price (each)'), '1.60'); // owner edits it
    await t.pump();
    expect(t.widget<TextFormField>(field('Selling price (each)')).controller!.text, '1.60');
  });
}

void otherUnitTests() {
  testWidgets('"Other..." in the unit and pack dropdowns lets you type your own', (t) async {
    await open(t, const Size(390, 844));
    expect(find.text('Type the unit'), findsNothing);

    // the menus are long lists, so choose the last entry the way the menu would
    Future<void> choose(String label) async {
      final dd = find.ancestor(of: find.text(label), matching: find.byType(DropdownButtonFormField<String>));
      t.widget<DropdownButtonFormField<String>>(dd.first).onChanged!('__other__');
      await t.pumpAndSettle();
    }

    await scrollTo(t, find.text('One item is counted in'));
    await choose('One item is counted in');
    expect(find.text('Type the unit'), findsOneWidget);
    await t.enterText(field('Type the unit'), 'Slab');
    await t.pump();

    await scrollTo(t, find.text('I buy it in packs'));
    await t.tap(find.text('I buy it in packs'));
    await t.pumpAndSettle();
    await scrollTo(t, find.text('The pack is called'));
    await choose('The pack is called');
    await t.enterText(field('Type what the pack is called'), 'Sleeve');
    await t.pump();
    expect(find.textContaining('How many items in one sleeve?'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
