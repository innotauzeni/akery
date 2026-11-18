import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/report_file_service.dart';
import '../services/report_service.dart';

final reportServiceProvider = Provider((_) => ReportService());
final reportFilesServiceProvider = Provider((_) => ReportFileService());

/// Bump to reload the saved-files list.
final reportsVersionProvider = StateProvider<int>((_) => 0);

final savedReportsProvider = FutureProvider.autoDispose<List<File>>((ref) {
  ref.watch(reportsVersionProvider);
  return ref.read(reportFilesServiceProvider).list();
});
