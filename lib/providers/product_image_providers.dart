import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/product_image_repository.dart';
import '../services/product_photo_service.dart';

final productImageRepoProvider = Provider((_) => ProductImageRepository());
final productPhotoServiceProvider = Provider((_) => ProductPhotoService());

/// A product's photo bytes (null = none). Cached, so scrolling a list never reloads it;
/// call `ref.invalidate(productImageProvider(id))` after changing a photo.
final productImageProvider = FutureProvider.family<Uint8List?, int>(
    (ref, productId) => ref.read(productImageRepoProvider).get(productId));
