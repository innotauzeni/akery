import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/currency.dart';
import '../core/spacing.dart';
import '../core/theme.dart';
import '../providers/dashboard_providers.dart';

/// Short money for chart labels: $950, $1.2k, $12k.
String compactMoney(int cents) {
  final v = cents / 100;
  if (v >= 10000) return '${Money.symbol}${(v / 1000).toStringAsFixed(0)}k';
  if (v >= 1000) return '${Money.symbol}${(v / 1000).toStringAsFixed(1)}k';
  return '${Money.symbol}${v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2)}';
}

/// Seven bars, one per day. Tap a bar to read its value. Today is gold.
/// Thin bars, rounded at the data end, flat on the baseline; quiet grid.
class SalesBarChart extends StatefulWidget {
  const SalesBarChart({super.key, required this.bars});
  final List<DayBar> bars;

  @override
  State<SalesBarChart> createState() => _SalesBarChartState();
}

class _SalesBarChartState extends State<SalesBarChart> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: 1.9,
      child: LayoutBuilder(builder: (context, box) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) {
            final slot = box.maxWidth / widget.bars.length;
            final i = (d.localPosition.dx / slot).floor().clamp(0, widget.bars.length - 1);
            setState(() => _selected = _selected == i ? null : i);
          },
          child: CustomPaint(
            size: Size(box.maxWidth, box.maxHeight),
            painter: _BarPainter(
              bars: widget.bars,
              selected: _selected,
              grid: scheme.outlineVariant.withValues(alpha: 0.55),
              axis: scheme.outlineVariant,
              ink: scheme.onSurface,
              muted: scheme.onSurfaceVariant,
              fontScale: context.scale,
            ),
          ),
        );
      }),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.bars,
    required this.selected,
    required this.grid,
    required this.axis,
    required this.ink,
    required this.muted,
    required this.fontScale,
  });

  final List<DayBar> bars;
  final int? selected;
  final Color grid, axis, ink, muted;
  final double fontScale;

  void _text(Canvas c, String s, Offset center, {required Color color, bool bold = false, double size = 11}) {
    final tp = TextPainter(
      text: TextSpan(
          text: s,
          style: TextStyle(
              color: color, fontSize: size * fontScale, fontWeight: bold ? FontWeight.w700 : FontWeight.w500)),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final top = 22.0 * fontScale; // room for value labels
    final bottom = 22.0 * fontScale; // room for day labels
    final plotH = size.height - top - bottom;
    final baseY = top + plotH;
    final maxV = math.max(1, bars.fold<int>(0, (m, b) => math.max(m, b.total)));

    // recessive grid: 3 lines (top, middle, baseline)
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final f in [1.0, 0.5]) {
      final y = baseY - plotH * f;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    canvas.drawLine(Offset(0, baseY), Offset(size.width, baseY), Paint()..color = axis..strokeWidth = 1);

    final slot = size.width / bars.length;
    final barW = math.min(slot * 0.46, 34 * fontScale);
    final today = DateTime.now();
    for (var i = 0; i < bars.length; i++) {
      final b = bars[i];
      final cx = slot * i + slot / 2;
      final isToday = b.day.year == today.year && b.day.month == today.month && b.day.day == today.day;
      final isSel = selected == i;
      final h = b.total <= 0 ? 0.0 : math.max(3.0, plotH * (b.total / maxV));
      if (h > 0) {
        final rect = RRect.fromRectAndCorners(
          Rect.fromLTWH(cx - barW / 2, baseY - h, barW, h),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        );
        final color = isToday ? Brand.gold : (isSel ? Brand.deepPurple : Brand.purple);
        canvas.drawRRect(rect, Paint()..color = color);
      }
      // labels: only today and the tapped bar carry a value
      if (isToday || isSel) {
        _text(canvas, compactMoney(b.total), Offset(cx, baseY - h - 10 * fontScale),
            color: ink, bold: true);
      }
      _text(canvas, DateFormat('E').format(b.day), Offset(cx, baseY + 12 * fontScale),
          color: isToday || isSel ? ink : muted, bold: isToday || isSel, size: 11);
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.bars != bars || old.selected != selected || old.grid != grid;
}

/// One segmented bar (healthy / low / out) with a legend that carries the
/// numbers, so meaning never depends on colour alone.
class StockHealthBar extends StatelessWidget {
  const StockHealthBar({super.key, required this.healthy, required this.low, required this.out});
  final int healthy, low, out;

  @override
  Widget build(BuildContext context) {
    final total = healthy + low + out;
    final segs = [
      (healthy, Brand.ok, 'In stock'),
      (low, Brand.warn, 'Low'),
      (out, Brand.danger, 'Out'),
    ];
    final h = 12 * context.scale;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(h / 2),
        child: SizedBox(
          height: h,
          child: total == 0
              ? ColoredBox(color: Theme.of(context).colorScheme.outlineVariant)
              : Row(children: [
                  for (final s in segs)
                    if (s.$1 > 0)
                      Expanded(
                        flex: s.$1,
                        child: Container(
                          margin: const EdgeInsets.only(right: 2), // 2px surface gap
                          color: s.$2,
                        ),
                      ),
                ]),
        ),
      ),
      SizedBox(height: context.gapSm * 1.5),
      Wrap(spacing: context.gapMd, runSpacing: context.gapXs, children: [
        for (final s in segs)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 10 * context.scale,
              height: 10 * context.scale,
              decoration: BoxDecoration(color: s.$2, shape: BoxShape.circle),
            ),
            SizedBox(width: context.gapXs * 1.5),
            Text('${s.$3}  ${s.$1}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
          ]),
      ]),
    ]);
  }
}
