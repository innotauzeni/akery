import 'package:workmanager/workmanager.dart';

import '../core/currency.dart';
import '../data/sale_repository.dart';
import '../data/settings_repository.dart';
import '../models/app_settings.dart';
import 'notification_service.dart';
import 'report_file_service.dart';
import 'report_formatter.dart';
import 'report_service.dart';
import 'sync_runner.dart';

const dailyOverdueTask = 'dailyOverdueCheck';
const dailyReportTask = 'dailyReportFile';
const syncTask = 'syncToAccounting';

/// The end-of-day report runs at about 9 pm.
const _reportHour = 21;

/// Runs in a background isolate (even when the app is closed).
/// Later phases add more tasks here (sync).
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, input) async {
    try {
      final settings = AppSettings.fromMap(await SettingsRepository().all());
      Money.symbol = settings.currencySymbol;
      switch (task) {
        case dailyOverdueTask:
          if (!settings.dailyNotify) return true;
          final n = await SaleRepository().overdueCustomerCount();
          if (n > 0) {
            await NotificationService.init();
            await NotificationService.showOverdue(n);
          }
        case syncTask:
          final r = await runSync();
          // offline / server down: ask WorkManager to retry later
          return r.error == null;
        case dailyReportTask:
          if (!settings.dailyReport) return true;
          // Android may run us a little after midnight: that still means "yesterday".
          final now = DateTime.now();
          final day = now.hour < 12 ? now.subtract(const Duration(days: 1)) : now;
          final data = await ReportService().dailySales(day);
          await ReportFileService()
              .write('daily_summary', ReportFormatter.toText(data), ext: 'txt');
      }
      return true;
    } catch (_) {
      return false; // WorkManager will retry
    }
  });
}

class BackgroundService {
  static Future<void> init() => Workmanager().initialize(callbackDispatcher);

  /// Schedules (or cancels) the daily background jobs from the settings.
  static Future<void> applySettings(AppSettings s) async {
    await _daily(dailyOverdueTask, s.dailyNotify, s.notifyHour, s.notifyMinute);
    await _daily(dailyReportTask, s.dailyReport, _reportHour, 0);
    await _syncEvery3Hours(s.apiUrl.isNotEmpty);
  }

  /// Tries to sync every few hours when the phone has internet.
  static Future<void> _syncEvery3Hours(bool enabled) async {
    if (!enabled) {
      await Workmanager().cancelByUniqueName(syncTask);
      return;
    }
    await Workmanager().registerPeriodicTask(
      syncTask,
      syncTask,
      frequency: const Duration(hours: 3),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
    );
  }

  static Future<void> _daily(String name, bool enabled, int hour, int minute) async {
    if (!enabled) {
      await Workmanager().cancelByUniqueName(name);
      return;
    }
    final now = DateTime.now();
    var next = DateTime(now.year, now.month, now.day, hour, minute);
    if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
    await Workmanager().registerPeriodicTask(
      name,
      name,
      frequency: const Duration(hours: 24),
      initialDelay: next.difference(now),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
    );
  }
}
