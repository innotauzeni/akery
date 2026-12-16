import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shop_tracker/services/storage_saver.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('shop name becomes a safe folder name', () {
    expect(StorageSaver.folderName("Mama Tendai's Shop"), "Mama Tendai's Shop");
    expect(StorageSaver.folderName('A/B: C*?"<>|'), 'A B C');
    expect(StorageSaver.folderName('   '), 'Akery Shop');
    expect(StorageSaver.folderName('...'), 'Akery Shop');
    expect(StorageSaver.folderName('x' * 100).length, 60);
  });

  test('file types', () {
    expect(StorageSaver.mimeFor('a.csv'), 'text/csv');
    expect(StorageSaver.mimeFor('a.zip'), 'application/zip');
    expect(StorageSaver.mimeFor('akery_backup.db'), 'application/octet-stream');
  });

  test('several CSV files go into one zip and come back unchanged', () {
    final dir = Directory.systemTemp.createTempSync('akery_zip_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final a = File(p.join(dir.path, 'products.csv'))..writeAsStringSync('name,qty\nRoll-on,20\n');
    final b = File(p.join(dir.path, 'customers.csv'))..writeAsStringSync('name\nTendai\n');
    final out = ZipDecoder().decodeBytes(StorageSaver.zip([a, b]));
    expect(out.files.map((f) => f.name), ['products.csv', 'customers.csv']);
    expect(String.fromCharCodes(out.files.first.content as List<int>), 'name,qty\nRoll-on,20\n');
  });

  test('saving to a folder sends the shop folder, sub-folder and files to the phone side', () async {
    const ch = MethodChannel('akery/storage');
    MethodCall? seen;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async {
      seen = c;
      return 2;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, null));

    final n = await StorageSaver(channel: ch).saveToFolder(
        'content://tree/primary%3ADocuments', 'Akery: Shop', [File('/x/products.csv'), File('/x/customers.csv')],
        subFolder: 'CSV 20261119_1000');
    expect(n, 2);
    expect(seen!.method, 'writeFilesToTree');
    final a = seen!.arguments as Map;
    expect(a['tree'], 'content://tree/primary%3ADocuments');
    expect(a['folders'], ['Akery Shop', 'CSV 20261119_1000']);
    expect((a['files'] as List).map((f) => f['name']), ['products.csv', 'customers.csv']);
    expect((a['files'] as List).first['mime'], 'text/csv');
  });
}
