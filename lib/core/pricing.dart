/// Pricing and profit maths for "I bought N items for X - what should I sell them for?".
/// All money is in cents. Cost per item can be a fraction of a cent (18.50 / 24 = 77.08 cents),
/// so the maths keeps that fraction and only the shown prices are rounded.
class PriceResult {
  final int priceCents; // selling price of one item
  final double profitEachCents; // can be negative (a loss)
  final double marginPct; // profit as a % of the selling price
  final double markupPct; // profit as a % of what it cost
  final int qty; // items bought
  final int totalCostCents; // what was paid for all of them

  const PriceResult({
    required this.priceCents,
    required this.profitEachCents,
    required this.marginPct,
    required this.markupPct,
    required this.qty,
    required this.totalCostCents,
  });

  /// Money you take if you sell every item at this price.
  int get revenueCents => priceCents * qty;

  /// Profit if you sell every item at this price (exact: uses the real total paid).
  int get totalProfitCents => revenueCents - totalCostCents;

  bool get isLoss => profitEachCents < 0;
}

/// "2 for ..." / "3 for ...": a price for a small bundle, with the discount vs buying singly.
class BundleResult {
  final int count;
  final int priceCents; // for the whole bundle
  final int savesCents; // compared with buying [count] at the single price
  final double profitCents; // profit on one bundle
  final double marginPct;

  const BundleResult(this.count, this.priceCents, this.savesCents, this.profitCents, this.marginPct);

  bool get isLoss => profitCents < 0;
}

class PricingCalc {
  const PricingCalc({required this.qty, required this.totalCostCents});

  /// How many single items you got.
  final int qty;

  /// What you paid for all of them, in cents.
  final int totalCostCents;

  bool get isValid => qty > 0 && totalCostCents > 0;

  /// What one item cost you (keeps the fraction of a cent).
  double get costEachCents => qty <= 0 ? 0 : totalCostCents / qty;

  /// The lowest price that does not lose money on each item (rounded up to a whole cent).
  int get breakEvenCents => costEachCents.ceil();

  /// A "shop-friendly" step to round a price UP to: 5c under 2.00, 10c under 10.00,
  /// 50c under 50.00, then whole units.
  static int niceStep(double cents) {
    if (cents < 200) return 5;
    if (cents < 1000) return 10;
    if (cents < 5000) return 50;
    return 100;
  }

  /// Rounds up to the next nice price so you never round your profit away.
  static int niceUp(double cents) {
    final step = niceStep(cents);
    return ((cents / step).ceil()) * step;
  }

  /// What happens if you sell each item at [priceCents].
  PriceResult evaluate(int priceCents) {
    final profit = priceCents - costEachCents;
    return PriceResult(
      priceCents: priceCents,
      profitEachCents: profit,
      marginPct: priceCents <= 0 ? 0 : profit / priceCents * 100,
      markupPct: costEachCents <= 0 ? 0 : profit / costEachCents * 100,
      qty: qty,
      totalCostCents: totalCostCents,
    );
  }

  /// The price that earns about [marginPct]% of the selling price (rounded up to a nice price).
  /// Margin 30% means 30 cents of every dollar you take is profit.
  PriceResult forMargin(double marginPct) {
    final m = marginPct.clamp(0, 95).toDouble();
    return evaluate(niceUp(costEachCents / (1 - m / 100)));
  }

  /// The price that adds [markupPct]% on top of the cost (rounded up to a nice price).
  PriceResult forMarkup(double markupPct) => evaluate(niceUp(costEachCents * (1 + markupPct / 100)));

  /// Four ready choices from "competitive" to "premium".
  List<PriceResult> standardOptions() => [for (final m in standardMargins) forMargin(m)];

  static const standardMargins = [20.0, 30.0, 40.0, 50.0];

  /// A price for [count] items together, [discountPct]% cheaper than buying them one by one.
  BundleResult bundle(int count, int singlePriceCents, double discountPct) {
    final full = singlePriceCents * count;
    final price = niceUp(full * (1 - discountPct.clamp(0, 90) / 100));
    final profit = price - costEachCents * count;
    return BundleResult(count, price, full - price, profit, price <= 0 ? 0 : profit / price * 100);
  }
}
