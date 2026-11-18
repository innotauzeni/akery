import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Reads / writes report files under
/// `<app documents>/reports/YYYY/MM/<name>_<yyyyMMdd_HHmm>.txt|csv`
class ReportFileService {
  /// Relative path used for a report (pure, easy to test).
  static String relativePath(String name, DateTime now, {String ext = 'txt'}) {
    final year = DateFormat('yyyy').format(now);
    final month = DateFormat('MM').format(now);
    final stamp = DateFormat('yyyyMMdd_HHmm').format(now);
    return p.posix.join('reports', year, month, '${name}_$stamp.$ext');
  }

  Future<Directory> _root() async =>
      Directory(p.join((await getApplicationDocumentsDirectory()).path, 'reports'));

  Future<File> write(String name, String content, {String ext = 'txt', DateTime? now}) async {
    final base = await getApplicationDocumentsDirectory();
    final rel = relativePath(name, now ?? DateTime.now(), ext: ext);
    final file = File(p.joinAll([base.path, ...p.posix.split(rel)]));
    await file.parent.create(recursive: true);
    return file.writeAsString(content, flush: true);
  }

  /// All saved reports, newest first.
  Future<List<File>> list() async {
    final root = await _root();
    if (!await root.exists()) return [];
    final files = <File>[];
    await for (final e in root.list(recursive: true)) {
      if (e is File && (e.path.endsWith('.txt') || e.path.endsWith('.csv'))) files.add(e);
    }
    files.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    return files;
  }

  Future<void> delete(File f) async {
    if (await f.exists()) await f.delete();
  }
}
