import 'package:flutter/material.dart';

import '../core/spacing.dart';
import '../core/theme.dart';
import '../models/product.dart';

/// Coloured pill showing stock level: green ok, amber low, red out.
class StockBadge extends StatelessWidget {
  const StockBadge(this.product, {super.key});
  final Product product;

  @override
  Widget build(BuildContext context) {
    final out = product.quantityInStock <= 0;
    final color = out ? Brand.danger : (product.isLowStock ? Brand.warn : Brand.ok);
    final label = out
        ? 'Out of stock'
        : (product.isLowStock
            ? 'Low • ${product.quantityInStock}'
            : '${product.quantityInStock} in stock');
    return Container(
      padding: EdgeInsets.symmetric(horizontal: context.gapSm * 1.5, vertical: context.gapXs),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label,
          style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13)),
    );
  }
}

/// Friendly empty-state with icon, message and optional action.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: EdgeInsets.all(context.gapLg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 56 * context.scale, color: Brand.purple.withValues(alpha: 0.4)),
              SizedBox(height: context.gapMd),
              Text(title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              if (message != null) ...[
                SizedBox(height: context.gapSm),
                Text(message!, textAlign: TextAlign.center),
              ],
              if (action != null) ...[SizedBox(height: context.gapMd), action!],
            ],
          ),
        ),
      );
}

/// Big tappable stat tile (label + value + icon).
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, required this.icon, this.color, this.onTap});
  final String label;
  final String value;
  final IconData icon;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Brand.purple;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(context.gapMd),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                  backgroundColor: c.withValues(alpha: 0.12),
                  child: Icon(icon, color: c)),
              SizedBox(height: context.gapSm * 1.5),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800)),
              ),
              Text(label, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

/// Large action card used on hub screens.
class ActionCard extends StatelessWidget {
  const ActionCard({super.key, required this.icon, required this.title, required this.subtitle, this.onTap, this.badge});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(context.gapMd),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24 * context.scale,
                  backgroundColor: Brand.purple.withValues(alpha: onTap == null ? 0.06 : 0.12),
                  child: Icon(icon, color: onTap == null ? Colors.grey : Brand.purple),
                ),
                SizedBox(width: context.gapMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700)),
                      Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
                if (badge != null)
                  Chip(label: Text(badge!), visualDensity: VisualDensity.compact)
                else if (onTap != null)
                  const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      );
}
