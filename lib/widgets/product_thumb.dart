import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../providers/product_image_providers.dart';

/// The product's photo as a small rounded square, or a tidy placeholder.
/// The picture is decoded at thumbnail size (cacheWidth), so long lists stay smooth.
class ProductThumb extends ConsumerWidget {
  const ProductThumb({super.key, required this.productId, this.size = 56, this.label});
  final int? productId;
  final double size;

  /// First letter shown on the placeholder.
  final String? label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = productId;
    final bytes = id == null ? null : ref.watch(productImageProvider(id)).valueOrNull;
    return ThumbBox(bytes: bytes, size: size, label: label);
  }
}

/// The drawing part (also used by the product form, which holds the picture before it is saved).
class ThumbBox extends StatelessWidget {
  const ThumbBox({super.key, this.bytes, this.size = 56, this.label});
  final Uint8List? bytes;
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.22);
    if (bytes != null) {
      final px = (size * MediaQuery.devicePixelRatioOf(context)).round();
      return ClipRRect(
        borderRadius: radius,
        child: Image.memory(
          bytes!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: px, // decode small
          gaplessPlayback: true,
          filterQuality: FilterQuality.low,
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: Brand.purple.withValues(alpha: 0.08), borderRadius: radius),
      alignment: Alignment.center,
      child: (label != null && label!.isNotEmpty)
          ? Text(label![0].toUpperCase(),
              style: TextStyle(color: Brand.purple, fontWeight: FontWeight.w800, fontSize: size * 0.4))
          : Icon(Icons.inventory_2_outlined, color: Brand.purple.withValues(alpha: 0.6), size: size * 0.45),
    );
  }
}
