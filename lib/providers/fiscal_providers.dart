import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/fiscal_manager.dart';
import '../services/fiscal_sync.dart';
import 'inventory_providers.dart';

final fiscalManagerProvider = Provider((_) => FiscalManager());

/// Bump after linking / unlinking so the screen reloads.
final fiscalVersionProvider = StateProvider<int>((_) => 0);

/// Null when this phone is not linked to a Fiscal account.
final fiscalLinkProvider = FutureProvider.autoDispose<FiscalLink?>((ref) {
  ref.watch(fiscalVersionProvider);
  return ref.read(fiscalManagerProvider).link();
});

final fiscalReadinessProvider = Provider.autoDispose<AsyncValue<FiscalReadiness>>(
    (ref) => ref.watch(allProductsProvider).whenData(FiscalMapper.readiness));
