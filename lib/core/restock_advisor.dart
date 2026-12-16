import '../models/product.dart';

enum Urgency { now, soon, ok, slow }

/// One line of "what to buy".
class RestockSuggestion {
  final Product product;
  final int soldQty; // in the look-back period
  final double perDay;
  final double? daysLeft; // null when nothing sold
  final int buyQty; // items (0 = nothing to buy)
  final Urgency urgency;
  final String reason;

  const RestockSuggestion({
    required this.product,
    required this.soldQty,
    required this.perDay,
    required this.daysLeft,
    required this.buyQty,
    required this.urgency,
    required this.reason,
  });

  /// Estimated cost of the suggested purchase, in cents.
  int get costCents => buyQty * product.costPrice;
}

/// Pure logic: turns "how much sold" and "how much is left" into a shopping list.
class RestockAdvisor {
  const RestockAdvisor({this.lookBackDays = 30, this.coverDays = 30});

  /// How many days of sales the numbers come from.
  final int lookBackDays;

  /// How many days of stock we want on the shelf after buying.
  final int coverDays;

  List<RestockSuggestion> advise(List<Product> products, Map<int, int> soldByProductId) {
    final out = <RestockSuggestion>[];
    for (final p in products) {
      final id = p.id;
      final sold = id == null ? 0 : (soldByProductId[id] ?? 0);
      final perDay = sold / lookBackDays;
      final stock = p.quantityInStock;
      final daysLeft = perDay > 0 ? stock / perDay : null;

      // How many to bring the shelf up to [coverDays] of sales (and never below the low-stock level).
      final target = perDay > 0 ? (perDay * coverDays).ceil() : 0;
      final wanted = target > p.lowStockLevel ? target : (sold > 0 ? p.lowStockLevel : 0);
      var buy = wanted - stock;
      if (buy < 0) buy = 0;
      // Round up to whole packs when the product is bought in packs.
      if (buy > 0 && p.hasPack) {
        final size = p.packSize;
        buy = ((buy + size - 1) ~/ size) * size;
      }

      Urgency u;
      String reason;
      if (stock <= 0 && sold > 0) {
        u = Urgency.now;
        reason = 'Sold out, and it sold $sold in the last $lookBackDays days.';
      } else if (daysLeft != null && daysLeft <= 7) {
        u = Urgency.now;
        reason = 'Only about ${daysLeft.ceil()} day${daysLeft.ceil() == 1 ? '' : 's'} of stock left at the current pace.';
      } else if (daysLeft != null && daysLeft <= 14) {
        u = Urgency.soon;
        reason = 'About ${daysLeft.round()} days of stock left.';
      } else if (stock <= p.lowStockLevel && stock > 0) {
        u = Urgency.soon;
        reason = 'Below your low-stock level (${p.lowStockLevel}).';
      } else if (sold == 0 && stock > 0) {
        u = Urgency.slow;
        reason = 'Nothing sold in $lookBackDays days. Do not buy more yet.';
        buy = 0;
      } else {
        u = Urgency.ok;
        reason = daysLeft == null ? 'Enough in stock.' : 'About ${daysLeft.round()} days of stock. Fine for now.';
        buy = 0;
      }
      if (sold == 0 && stock <= 0) continue; // never sold, none left: nothing to say
      out.add(RestockSuggestion(
        product: p,
        soldQty: sold,
        perDay: perDay,
        daysLeft: daysLeft,
        buyQty: buy,
        urgency: u,
        reason: reason,
      ));
    }
    out.sort((a, b) {
      final c = a.urgency.index.compareTo(b.urgency.index);
      if (c != 0) return c;
      return (a.daysLeft ?? 9999).compareTo(b.daysLeft ?? 9999);
    });
    return out;
  }
}
