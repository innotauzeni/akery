import 'package:flutter/material.dart';

/// Responsive helpers: no fixed pixel layouts. Every gap scales with the
/// screen width, and wide screens (tablets / landscape) get centred content.
extension Responsive on BuildContext {
  double get screenWidth => MediaQuery.sizeOf(this).width;

  /// 1.0 on a ~390dp phone; shrinks on small phones, grows on tablets.
  double get scale => (screenWidth / 390).clamp(0.85, 1.3);

  double get gapXs => 4 * scale;
  double get gapSm => 8 * scale;
  double get gapMd => 16 * scale;
  double get gapLg => 24 * scale;
  double get gapXl => 32 * scale;

  /// Screen edge padding.
  EdgeInsets get pagePadding => EdgeInsets.all(gapMd);

  bool get isWide => screenWidth >= 720;
}

/// Centres content and caps its width on tablets so lines stay readable.
///
/// Its height always follows its child (heightFactor: 1). Without that, an [Align]
/// grows to fill any bounded height, and inside a Scaffold's bottomNavigationBar that
/// made the bar as tall as the whole screen and hid the page.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child, this.maxWidth = 760});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      );
}

/// Lays tiles out in as many equal columns as fit (min tile width), so the
/// same screen works on a small phone (1–2 columns) and a tablet (4+).
class AdaptiveGrid extends StatelessWidget {
  const AdaptiveGrid({super.key, required this.children, this.minTileWidth = 150});
  final List<Widget> children;
  final double minTileWidth;

  @override
  Widget build(BuildContext context) {
    final sp = context.gapSm * 1.5;
    return LayoutBuilder(builder: (context, box) {
      final cols = ((box.maxWidth + sp) / (minTileWidth + sp)).floor().clamp(1, 6);
      final w = (box.maxWidth - sp * (cols - 1)) / cols;
      return Wrap(
        spacing: sp,
        runSpacing: sp,
        children: [for (final c in children) SizedBox(width: w, child: c)],
      );
    });
  }
}
