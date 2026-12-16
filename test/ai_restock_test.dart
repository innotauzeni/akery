import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shop_tracker/core/restock_advisor.dart';
import 'package:shop_tracker/data/customer_repository.dart';
import 'package:shop_tracker/data/sale_repository.dart';
import 'package:shop_tracker/models/customer.dart';
import 'package:shop_tracker/models/product.dart';
import 'package:shop_tracker/screens/ai/ai_chat_screen.dart';
import 'package:shop_tracker/screens/stock/pricing_calculator_screen.dart';
import 'package:shop_tracker/services/ai_client.dart';
import 'package:shop_tracker/services/business_snapshot.dart';

Product prod(int id, String name, {int stock = 0, int low = 5, int cost = 100, int price = 200, int packSize = 1}) =>
    Product(
      id: id,
      name: name,
      category: 'Other',
      costPrice: cost,
      sellingPrice: price,
      quantityInStock: stock,
      lowStockLevel: low,
      packSize: packSize,
      packName: packSize > 1 ? 'case' : null,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );

AiConfig cfg(AiProvider p, {String model = 'm1', String base = ''}) => AiConfig(
    provider: p, model: model, baseUrl: base.isEmpty ? p.defaultBaseUrl : base, apiKey: 'SECRET-KEY');

void main() {
  group('restock advisor', () {
    test('sold-out seller is "now"; slow stock is never re-bought', () {
      final r = const RestockAdvisor().advise(
        [prod(1, 'Roll-on', stock: 0), prod(2, 'Perfume', stock: 50), prod(3, 'Foam', stock: 100)],
        {1: 60, 3: 0},
      );
      final byName = {for (final s in r) s.product.name: s};
      expect(byName['Roll-on']!.urgency, Urgency.now);
      expect(byName['Roll-on']!.buyQty, 60); // 2 a day for 30 days
      expect(byName['Foam']!.urgency, Urgency.slow);
      expect(byName['Foam']!.buyQty, 0);
      expect(byName.containsKey('Perfume'), isTrue); // has stock, no sales => slow
      expect(r.first.product.name, 'Roll-on'); // most urgent first
    });

    test('buy quantity covers 30 days minus what is on the shelf', () {
      final s = const RestockAdvisor().advise([prod(1, 'A', stock: 10)], {1: 90}).single;
      // 3/day => 90 needed, 10 in stock
      expect(s.buyQty, 80);
      expect(s.urgency, Urgency.now); // 10 / 3 = 3.3 days left
    });

    test('rounds up to whole cases', () {
      final s = const RestockAdvisor().advise([prod(1, 'Perfume', stock: 0, packSize: 12)], {1: 50}).single;
      expect(s.buyQty % 12, 0);
      expect(s.buyQty, 60); // 50 needed -> 5 cases
    });

    test('never-sold and empty products are left out; healthy stock buys nothing', () {
      final r = const RestockAdvisor().advise([prod(1, 'Ghost', stock: 0), prod(2, 'Fine', stock: 500)], {2: 30});
      expect(r.map((e) => e.product.name), ['Fine']);
      expect(r.single.buyQty, 0);
      expect(r.single.urgency, Urgency.ok);
    });
  });

  group('AI clients (no network)', () {
    test('Gemini: request shape and answer parsing', () async {
      late http.Request seen;
      final c = AiClient(cfg(AiProvider.gemini, model: 'gemini-x'), client: MockClient((req) async {
        seen = req;
        return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'text': 'Buy roll-ons'}
                    ]
                  }
                }
              ]
            }),
            200);
      }));
      final a = await c.chat([const AiMessage(true, 'hi'), const AiMessage(false, 'hello'), const AiMessage(true, 'buy?')],
          system: 'SYS');
      expect(a, 'Buy roll-ons');
      expect(seen.url.toString(), endsWith('/models/gemini-x:generateContent'));
      expect(seen.headers['x-goog-api-key'], 'SECRET-KEY');
      expect(seen.url.toString().contains('SECRET-KEY'), isFalse, reason: 'key must not be in the URL');
      final body = jsonDecode(seen.body) as Map;
      expect(body['systemInstruction']['parts'][0]['text'], 'SYS');
      expect((body['contents'] as List).map((e) => e['role']), ['user', 'model', 'user']);
    });

    test('OpenRouter / OpenAI / custom: chat completions', () async {
      for (final p in [AiProvider.openrouter, AiProvider.openai, AiProvider.custom]) {
        late http.Request seen;
        final c = AiClient(cfg(p, model: 'vendor/model', base: p == AiProvider.custom ? 'https://x.example/v1/' : ''),
            client: MockClient((req) async {
          seen = req;
          return http.Response(
              jsonEncode({
                'choices': [
                  {
                    'message': {'content': 'ok ${p.id}'}
                  }
                ]
              }),
              200);
        }));
        expect(await c.chat([const AiMessage(true, 'q')], system: 'S'), 'ok ${p.id}');
        expect(seen.url.path.endsWith('/chat/completions'), isTrue, reason: p.id);
        expect(seen.url.toString().contains('//chat'), isFalse, reason: 'trailing slash handled');
        expect(seen.headers['Authorization'], 'Bearer SECRET-KEY');
        final body = jsonDecode(seen.body) as Map;
        expect(body['model'], 'vendor/model');
        expect(body['messages'][0], {'role': 'system', 'content': 'S'});
      }
    });

    test('Anthropic: headers and body', () async {
      late http.Request seen;
      final c = AiClient(cfg(AiProvider.anthropic), client: MockClient((req) async {
        seen = req;
        return http.Response(
            jsonEncode({
              'content': [
                {'type': 'text', 'text': 'Hello'}
              ]
            }),
            200);
      }));
      expect(await c.chat([const AiMessage(true, 'q')], system: 'S'), 'Hello');
      expect(seen.headers['x-api-key'], 'SECRET-KEY');
      expect(seen.headers['anthropic-version'], isNotEmpty);
      final body = jsonDecode(seen.body) as Map;
      expect(body['system'], 'S');
      expect(body['max_tokens'], greaterThan(0));
    });

    test('list models for Gemini (only chat-capable) and OpenAI-style', () async {
      final g = AiClient(cfg(AiProvider.gemini), client: MockClient((_) async => http.Response(
          jsonEncode({
            'models': [
              {'name': 'models/gemini-b', 'supportedGenerationMethods': ['generateContent']},
              {'name': 'models/embed-a', 'supportedGenerationMethods': ['embedContent']},
              {'name': 'models/gemini-a', 'supportedGenerationMethods': ['generateContent']},
            ]
          }),
          200)));
      expect(await g.listModels(), ['gemini-a', 'gemini-b']);

      final o = AiClient(cfg(AiProvider.openrouter), client: MockClient((_) async => http.Response(
          jsonEncode({
            'data': [
              {'id': 'z/model'},
              {'id': 'a/model'}
            ]
          }),
          200)));
      expect(await o.listModels(), ['a/model', 'z/model']);
    });

    test('errors become plain sentences', () async {
      Future<String> msg(int code, Object body) async {
        final c = AiClient(cfg(AiProvider.openai), client: MockClient((_) async => http.Response(jsonEncode(body), code)));
        try {
          await c.chat([const AiMessage(true, 'q')]);
        } on AiException catch (e) {
          return e.message;
        }
        return '';
      }

      expect(await msg(401, {'error': {'message': 'bad key'}}), allOf(contains('key was refused'), contains('bad key')));
      expect(await msg(429, {'error': 'slow down'}), contains('Too many'));
      expect(await msg(404, {}), contains('model'));

      final offline = AiClient(cfg(AiProvider.openai), client: MockClient((_) async => throw Exception('SocketException')));
      await expectLater(offline.chat([const AiMessage(true, 'q')]), throwsA(isA<AiException>()));
    });

    test('refuses to call without a key', () async {
      final c = AiClient(
          const AiConfig(provider: AiProvider.openai, model: 'm', baseUrl: 'https://x', apiKey: ''),
          client: MockClient((_) async => fail('must not call the network')));
      await expectLater(c.chat([const AiMessage(true, 'q')]), throwsA(isA<AiException>()));
    });
  });

  group('business snapshot privacy', () {
    SnapshotData data({required bool share}) => SnapshotData(
          shopName: 'Akery',
          now: DateTime(2026, 11, 19),
          products: [prod(1, 'Roll-on', stock: 3)],
          sales30: {1: const ProductSales(1, 40, 8000, 4000)},
          salesToday: 1000,
          profitToday: 400,
          sales7: 5000,
          profit7: 2000,
          salesMonth: 20000,
          profitMonth: 9000,
          expensesMonth: 1000,
          shareNames: share,
          debtors: [
            CustomerBalance(
                Customer(
                    id: 1,
                    name: 'Tendai Moyo',
                    phone: '+263771234567',
                    whatsappNumber: '+263771234567',
                    email: 'tendai@example.com',
                    notes: 'lives near the church',
                    createdAt: DateTime(2026, 1, 1)),
                2500,
                1000),
          ],
        );

    test('names hidden by default; phone, email and notes never sent', () {
      final t = BusinessSnapshot.build(data(share: false));
      expect(t, contains('Customer 1 owes'));
      for (final secret in ['Tendai', '+263771234567', '263771234567', 'tendai@example.com', 'church']) {
        expect(t.contains(secret), isFalse, reason: secret);
      }
      expect(t, contains('Roll-on'));
      expect(t, contains('40')); // sold in 30 days
    });

    test('names only when allowed, still no contact details', () {
      final t = BusinessSnapshot.build(data(share: true));
      expect(t, contains('Tendai Moyo owes'));
      expect(t.contains('+263'), isFalse);
      expect(t.contains('@example.com'), isFalse);
    });
  });

  group('screens', () {
    testWidgets('calculator: 24 for 18.50 shows cost each and four price cards', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: PricingCalculatorScreen()));
      expect(find.text('Enter what you bought'), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '24');
      await tester.enterText(fields.at(1), '18.50');
      await tester.pump();
      expect(find.text('Each item costs you'), findsOneWidget);
      expect(find.textContaining('Break-even price'), findsOneWidget);
      expect(find.text('Competitive'), findsOneWidget);
      expect(find.text('Premium'), findsOneWidget);
    });

    testWidgets('calculator returns the chosen price in cents', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      int? result;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () async => result = await Navigator.push<int>(
                c,
                MaterialPageRoute(
                    builder: (_) => const PricingCalculatorScreen(
                        initialQty: 24, initialTotalCostCents: 1850, returnPrice: true))),
            child: const Text('open'),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.textContaining('as the selling price'), 300,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(find.textContaining('as the selling price'));
      await tester.pumpAndSettle();
      expect(result, 115); // "Fair" = 30% margin => 1.15
    });

    testWidgets('MarkdownLite shows bold and bullets without the symbols', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: MarkdownLite('## Plan\n- Buy **24** roll-ons\nDone'))));
      expect(find.textContaining('**'), findsNothing);
      expect(find.textContaining('##'), findsNothing);
      expect(find.text('•'), findsOneWidget);
    });
  });
}
