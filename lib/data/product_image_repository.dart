import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';

import '../core/constants.dart';
import '../core/db_helper.dart';

/// Product photos. Kept in their own table (not on the product row) so the product list
/// never loads image data, and so a full backup carries the photos with it.
class ProductImageRepository {
  ProductImageRepository([DbHelper? helper]) : _helper = helper ?? DbHelper.instance;
  final DbHelper _helper;

  Future<Uint8List?> get(int productId) async {
    final db = await _helper.database;
    final rows = await db.query(T.productImages,
        columns: ['image'], where: 'product_id = ?', whereArgs: [productId], limit: 1);
    if (rows.isEmpty) return null;
    final v = rows.first['image'];
    return v is Uint8List ? v : (v is List<int> ? Uint8List.fromList(v) : null);
  }

  Future<void> set(int productId, Uint8List bytes) async {
    final db = await _helper.database;
    await db.insert(
      T.productImages,
      {'product_id': productId, 'image': bytes, 'updated_at': DateTime.now().toIso8601String()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> remove(int productId) async {
    final db = await _helper.database;
    await db.delete(T.productImages, where: 'product_id = ?', whereArgs: [productId]);
  }

  /// Which products have a photo (one cheap query, no image data).
  Future<Set<int>> idsWithPhoto() async {
    final db = await _helper.database;
    final rows = await db.query(T.productImages, columns: ['product_id']);
    return {for (final r in rows) r['product_id'] as int};
  }
}
