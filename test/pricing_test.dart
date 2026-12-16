import 'package:flutter_test/flutter_test.dart';
import 'package:shop_tracker/core/pricing.dart';
import 'package:shop_tracker/models/product.dart';

void main() {
  unitWordTests();
  // "I buy 24 roll-ons for 18.50"
  const calc = PricingCalc(qty: 24, totalCostCents: 1850);

  test('cost of each item keeps the fraction of a cent', () {
    expect(calc.costEachCents, closeTo(77.0833, 0.001));
    expect(calc.breakEvenCents, 78);
    expect(calc.isValid, isTrue);
    expect(const PricingCalc(qty: 0, totalCostCents: 100).isValid, isFalse);
    expect(const PricingCalc(qty: 5, totalCostCents: 0).isValid, isFalse);
  });

  test('profit if sold at a price: uses the exact total paid, not a rounded cost each', () {
    final r = calc.evaluate(120); // sell each at 1.20
    expect(r.revenueCents, 2880);
    expect(r.totalProfitCents, 1030); // 28.80 - 18.50
    expect(r.profitEachCents, closeTo(42.92, 0.01));
    expect(r.marginPct, closeTo(35.76, 0.01)); // of the selling price
    expect(r.markupPct, closeTo(55.68, 0.01)); // of the cost
    expect(r.isLoss, isFalse);
  });

  test('selling below cost is flagged as a loss', () {
    final r = calc.evaluate(70);
    expect(r.isLoss, isTrue);
    expect(r.totalProfitCents, 24 * 70 - 1850); // -170
    expect(r.profitEachCents, lessThan(0));
    expect(calc.evaluate(78).isLoss, isFalse); // the break-even price already makes a tiny profit
  });

  test('suggested prices for 20/30/40/50% margin: rounded UP so the margin is never lost', () {
    final options = calc.standardOptions();
    expect(options.length, 4);
    for (var i = 0; i < 4; i++) {
      expect(options[i].marginPct, greaterThanOrEqualTo(PricingCalc.standardMargins[i] - 0.001),
          reason: 'margin ${PricingCalc.standardMargins[i]}');
    }
    // prices go up with the margin and are all above cost
    final prices = options.map((o) => o.priceCents).toList();
    expect(prices, [...prices]..sort());
    expect(prices.first, greaterThan(calc.breakEvenCents));
    expect(options[1].priceCents, 115); // 30% margin: 77.08 / 0.70 = 110.12 -> 1.15
    expect(options[1].totalProfitCents, 24 * 115 - 1850); // 9.10 on all 24
  });

  test('markup is on top of cost', () {
    final r = calc.forMarkup(50); // cost + 50%
    expect(r.priceCents, 120); // 77.08 * 1.5 = 115.6 -> 1.20
    expect(r.markupPct, greaterThanOrEqualTo(50));
  });

  test('nice rounding steps', () {
    expect(PricingCalc.niceUp(110.12), 115);
    expect(PricingCalc.niceUp(199), 200);
    expect(PricingCalc.niceUp(731), 740); // under 10.00 -> step 10c
    expect(PricingCalc.niceUp(2301), 2350); // under 50.00 -> step 50c
    expect(PricingCalc.niceUp(7001), 7100); // above -> whole units
    expect(PricingCalc.niceUp(100), 100); // already nice stays
  });

  test('bundle deals: 3 for less than 3 singles, and still a profit', () {
    final b = calc.bundle(3, 120, 5); // 3 x 1.20 = 3.60, 5% off
    expect(b.count, 3);
    expect(b.priceCents, 350); // 3.42 -> rounded up to 3.50 (10c steps under 10.00)
    expect(b.savesCents, 360 - 350);
    expect(b.profitCents, closeTo(350 - 77.0833 * 3, 0.01));
    expect(b.isLoss, isFalse);
    final bad = calc.bundle(2, 80, 40); // a big discount can lose money: say so
    expect(bad.isLoss, isTrue);
  });

  test('a bought-by-the-case example: 9 cases of 12 at 96.00 a case', () {
    const c = PricingCalc(qty: 9 * 12, totalCostCents: 9 * 9600);
    expect(c.costEachCents, 800);
    final r = c.forMargin(30); // 8.00 / 0.7 = 11.43 -> 11.50
    expect(r.priceCents, 1150);
    expect(r.totalProfitCents, 108 * 1150 - 86400);
  });
}

void unitWordTests() {
  test('units and pack names read correctly for 1 and many', () {
    expect(pluralize('box', 2), 'boxes');
    expect(pluralize('box', 1), 'box');
    expect(pluralize('tonne', 3), 'tonnes');
    expect(pluralize('dozen', 2), 'dozens');
    expect(pluralize('bag', 5), 'bags');
    expect(pluralize('ml', 500), 'ml');
    expect(pluralize('kg', 2), 'kg');
    expect(pluralize('each', 2), 'each');
    for (final u in ['case', 'pack', 'dozen', 'bag', 'ml', 'tonne']) {
      expect(productUnits.contains(u), isTrue, reason: u);
    }
    expect(packNames, containsAll(['case', 'pack', 'dozen', 'bag', 'box', 'carton']));
  });
}
