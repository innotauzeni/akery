import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/currency.dart';
import '../models/app_settings.dart';
import '../services/background_service.dart';
import 'inventory_providers.dart';
import 'repositories.dart';

final appSettingsProvider = FutureProvider.autoDispose<AppSettings>((ref) async {
  ref.watch(inventoryVersionProvider);
  return AppSettings.fromMap(await ref.read(settingsRepoProvider).all());
});

/// Saves everything, updates the currency symbol and reschedules the daily check.
Future<void> saveSettings(WidgetRef ref, AppSettings s) async {
  final repo = ref.read(settingsRepoProvider);
  for (final e in s.toMap().entries) {
    await repo.set(e.key, e.value);
  }
  Money.symbol = s.currencySymbol;
  try {
    await BackgroundService.applySettings(s);
  } catch (_) {
    // scheduling can fail on unusual devices; settings are still saved
  }
  refreshInventory(ref);
}
