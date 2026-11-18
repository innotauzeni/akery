import '../core/constants.dart';
import '../data/settings_repository.dart';

/// All user-editable settings, with defaults.
class AppSettings {
  final String shopName;
  final String ownerPhone;
  final String apiUrl;
  final String currencySymbol;
  final int creditDays;
  final String reminderTemplate;
  final bool dailyNotify;
  final bool dailyReport; // auto-write the daily summary file each evening
  final int notifyHour;
  final int notifyMinute;

  const AppSettings({
    this.shopName = defaultShopName,
    this.ownerPhone = '',
    this.apiUrl = '',
    this.currencySymbol = defaultCurrencySymbol,
    this.creditDays = defaultCreditDays,
    this.reminderTemplate = defaultReminderTemplate,
    this.dailyNotify = true,
    this.dailyReport = true,
    this.notifyHour = 8,
    this.notifyMinute = 0,
  });

  factory AppSettings.fromMap(Map<String, String> m) {
    String s(String k, String d) => (m[k] == null || m[k]!.trim().isEmpty) ? d : m[k]!;
    return AppSettings(
      shopName: s(SK.shopName, defaultShopName),
      ownerPhone: m[SK.ownerPhone] ?? '',
      apiUrl: (m[SK.apiUrl] ?? '').trim(),
      currencySymbol: s(SK.currencySymbol, defaultCurrencySymbol),
      creditDays: int.tryParse(m[SK.creditDays] ?? '') ?? defaultCreditDays,
      reminderTemplate: s(SK.reminderTemplate, defaultReminderTemplate),
      dailyNotify: (m[SK.dailyNotify] ?? '1') == '1',
      dailyReport: (m[SK.dailyReport] ?? '1') == '1',
      notifyHour: int.tryParse(m[SK.notifyHour] ?? '') ?? 8,
      notifyMinute: int.tryParse(m[SK.notifyMinute] ?? '') ?? 0,
    );
  }

  Map<String, String> toMap() => {
        SK.shopName: shopName,
        SK.ownerPhone: ownerPhone,
        SK.apiUrl: apiUrl,
        SK.currencySymbol: currencySymbol,
        SK.creditDays: '$creditDays',
        SK.reminderTemplate: reminderTemplate,
        SK.dailyNotify: dailyNotify ? '1' : '0',
        SK.dailyReport: dailyReport ? '1' : '0',
        SK.notifyHour: '$notifyHour',
        SK.notifyMinute: '$notifyMinute',
      };
}
