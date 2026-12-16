import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shop_tracker/core/theme.dart';
import 'package:shop_tracker/providers/fiscal_providers.dart';
import 'package:shop_tracker/screens/fiscal/fiscal_screen.dart';
import 'package:shop_tracker/services/fiscal_api.dart';
import 'package:shop_tracker/services/fiscal_manager.dart';
import 'package:shop_tracker/services/fiscal_sync.dart';

/// Answers without touching the network or secure storage.
class FakeManager extends FiscalManager {
  FakeManager(this.session);
  final FiscalSession session;

  @override
  Future<FiscalSession> checkStatus() async => session;
}

Future<void> pumpScreen(WidgetTester t, Size size, {FiscalLink? link, FiscalSession? session}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [
      fiscalLinkProvider.overrideWith((ref) async => link),
      fiscalManagerProvider.overrideWithValue(FakeManager(session ?? const FiscalSession(permissions: ['inventory.manage']))),
      fiscalReadinessProvider.overrideWith((ref) => const AsyncData(FiscalReadiness(12, 3, 5, 12, 1))),
    ],
    child: MaterialApp(theme: buildTheme(), home: const FiscalScreen()),
  ));
  await t.pumpAndSettle();
}

void main() {
  const sizes = {
    'small phone': Size(320, 568),
    'normal phone': Size(390, 844),
    'tablet': Size(900, 1200),
  };

  for (final e in sizes.entries) {
    testWidgets('not linked: explains Fiscal, offers sign-up and sign-in (${e.key})', (t) async {
      await pumpScreen(t, e.value);
      expect(t.takeException(), isNull); // no overflow
      expect(find.text('What is Fiscal?'), findsOneWidget);
      expect(find.text('Create a Fiscal account online'), findsOneWidget);
      // on a small phone the sign-in form is below the fold: scroll to it like a user would
      await t.scrollUntilVisible(find.text('Link my account'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('Link my account'), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(2)); // identifier + password
      await t.scrollUntilVisible(find.textContaining('not stored on this phone'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.textContaining('not stored on this phone'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('linked: shows the company, readiness counts and the send button (${e.key})', (t) async {
      await pumpScreen(
        t,
        e.value,
        link: FiscalLink('https://fiscalapi.daraerp.co.zw', 'Demo Boutique (Pvt) Ltd', 'owner@demo.co.zw', 'USD', null),
        session: const FiscalSession(permissions: ['inventory.manage'], demoOnly: true),
      );
      expect(t.takeException(), isNull);
      expect(find.text('Demo Boutique (Pvt) Ltd'), findsOneWidget);
      expect(find.text('12 products'), findsOneWidget);
      expect(find.text('3 without an HS code'), findsOneWidget);
      expect(find.text('5 without a VAT %'), findsOneWidget);
      expect(find.text('Check and send'), findsOneWidget);
      expect(find.textContaining('Free trial'), findsOneWidget); // demo-only banner
    });
  }

  testWidgets('a Fiscal user without the stock permission is warned but can still try (the server decides)', (t) async {
    await pumpScreen(
      t,
      const Size(390, 844),
      link: FiscalLink('https://fiscalapi.daraerp.co.zw', 'Acme', 'a@acme.co.zw', 'USD', null),
      session: const FiscalSession(permissions: ['receipts.view'], roles: ['Viewer']),
    );
    expect(find.textContaining('does not include "keep stock"'), findsOneWidget);
    expect(find.textContaining('Viewer'), findsOneWidget); // names the role Fiscal reported
    final button = t.widget<FilledButton>(find.ancestor(of: find.text('Check and send'), matching: find.byType(FilledButton)));
    expect(button.onPressed, isNotNull); // not blocked by a guess
  });

  testWidgets('an unpaid subscription shows the pay prompt', (t) async {
    await pumpScreen(
      t,
      const Size(390, 844),
      link: FiscalLink('https://fiscalapi.daraerp.co.zw', 'Acme', 'a@acme.co.zw', 'USD', null),
      session: const FiscalSession(permissions: ['inventory.manage'], billingLocked: true),
    );
    expect(find.textContaining('subscription is not paid'), findsOneWidget);
    expect(find.text('Open Fiscal to pay'), findsOneWidget);
  });
}
