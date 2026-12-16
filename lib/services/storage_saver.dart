import 'dart:io';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../data/settings_repository.dart';

/// Saves backup and CSV files where the owner wants them: a folder on the phone (a sub-folder named
/// after the shop is created inside it), or any app that offers a place to save (Google Drive, OneDrive...).
class StorageSaver {
  StorageSaver({SettingsRepository? settings, MethodChannel? channel})
      : _settings = settings ?? SettingsRepository(),
        _channel = channel ?? const MethodChannel('akery/storage');
  final SettingsRepository _settings;
  final MethodChannel _channel;

  static const folderKey = 'backup_folder_uri';

  /// "Mama Tendai's Shop" -> a name that is safe as a folder name on any storage.
  static String folderName(String shopName) {
    final cleaned = shopName.replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    final noDots = cleaned.replaceAll(RegExp(r'^\.+|\.+$'), '').trim();
    return noDots.isEmpty ? 'Akery Shop' : (noDots.length > 60 ? noDots.substring(0, 60).trim() : noDots);
  }

  static String mimeFor(String fileName) {
    final e = p.extension(fileName).toLowerCase();
    return switch (e) {
      '.csv' => 'text/csv',
      '.zip' => 'application/zip',
      '.txt' => 'text/plain',
      _ => 'application/octet-stream',
    };
  }

  Future<String?> savedFolder() => _settings.get(folderKey);

  /// Lets the owner pick a folder on the phone (or SD card). Returns its address, or null if cancelled.
  Future<String?> pickFolder() async {
    final uri = await FilePicker.pickDirectory(dialogTitle: 'Choose where to keep your backups');
    if (uri == null) return null;
    await _settings.set(folderKey, uri.toString());
    return uri.toString();
  }

  /// Copies [files] into `<folder>/<shop name>/[subFolder]`. Returns how many files were written.
  Future<int> saveToFolder(String treeUri, String shopName, List<File> files, {String? subFolder}) async {
    final n = await _channel.invokeMethod<int>('writeFilesToTree', {
      'tree': treeUri,
      'folders': [folderName(shopName), if (subFolder != null && subFolder.isNotEmpty) subFolder],
      'files': [
        for (final f in files) {'path': f.path, 'name': p.basename(f.path), 'mime': mimeFor(f.path)}
      ],
    });
    return n ?? 0;
  }

  /// Opens the phone's "Save as" screen so the owner can choose any place, including Google Drive or OneDrive.
  /// Returns true when saved, false when cancelled.
  Future<bool> saveAs(String fileName, List<int> bytes) async {
    final uri = await FilePicker.saveFile(
      fileName: fileName,
      bytes: Uint8List.fromList(bytes),
      mimeType: mimeFor(fileName),
      dialogTitle: 'Save to...',
    );
    return uri != null;
  }

  /// Several files in one zip, so "Save to..." needs only one tap.
  static List<int> zip(List<File> files) {
    final a = Archive();
    for (final f in files) {
      final bytes = f.readAsBytesSync();
      a.addFile(ArchiveFile(p.basename(f.path), bytes.length, bytes));
    }
    return ZipEncoder().encode(a);
  }
}
