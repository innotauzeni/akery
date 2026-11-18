import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/currency.dart';
import 'core/db_helper.dart';
import 'core/theme.dart';
import 'data/settings_repository.dart';
import 'screens/auth/splash_screen.dart';
import 'services/background_service.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DbHelper.instance.database; // create / migrate the database
  final symbol = await SettingsRepository().get(SK.currencySymbol);
  if (symbol != null && symbol.isNotEmpty) Money.symbol = symbol;
  await NotificationService.init();
  await NotificationService.checkLaunch();
  try {
    await BackgroundService.init();
  } catch (_) {
    // background work is optional; the app still works without it
  }
  runApp(const ProviderScope(child: ShopTrackerApp()));
}

class ShopTrackerApp extends StatelessWidget {
  const ShopTrackerApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Akery Shop',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const SplashScreen(),
      );
}
