import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shop_tracker/core/developer_info.dart';
import 'package:shop_tracker/screens/more/about_screen.dart';
import 'package:shop_tracker/screens/more/legal_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('About shows the developer and contact details on a small phone', (tester) async {
    tester.view.physicalSize = const Size(640, 1136); // 320 x 568 logical
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
    expect(find.text('Innocent Tauzeni'), findsOneWidget);
    expect(find.textContaining('5+ years'), findsOneWidget);
    expect(find.text('Harare, Zimbabwe'), findsOneWidget);
    expect(find.text('support@daraerp.co.zw'), findsOneWidget);
    expect(find.text('+263 77 491 4150'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Terms and conditions'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Privacy policy'), findsOneWidget);
    expect(find.text('Terms and conditions'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('contact details are exactly what the developer gave', () {
    expect(DeveloperInfo.phones.map((p) => p.dial), ['+263774914150', '+263719914150']);
    expect(DeveloperInfo.linkedIn, 'https://www.linkedin.com/in/innocent-tauzeni-a5a18273/');
    expect(DeveloperInfo.github, 'https://github.com/innotauzeni');
    expect(DeveloperInfo.website, 'https://daraerp.co.zw');
  });

  for (final d in LegalDoc.values) {
    testWidgets('${d.title} is bundled and readable offline', (tester) async {
      await tester.pumpWidget(MaterialApp(home: LegalScreen(d)));
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.textContaining('support@daraerp.co.zw'), findsWidgets);
      expect(find.textContaining('**'), findsNothing);
    });
  }

  test('the shipped version matches pubspec', () {
    final v = RegExp(r'^version:\s*([\d.]+)\+', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync());
    expect(v!.group(1), DeveloperInfo.appVersion);
  });
}
