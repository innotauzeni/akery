import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shop_tracker/core/spacing.dart';

/// Regression: ContentWidth used inside a Scaffold's bottomNavigationBar must only be as tall
/// as its content. It used to expand to the whole screen, hiding the page body
/// (seen on Sell, Checkout, Stock entry and Stock take).
void main() {
  for (final size in const [Size(320, 568), Size(390, 844), Size(900, 1200)]) {
    testWidgets('a ContentWidth bottom bar leaves the body visible (${size.width.toInt()}x${size.height.toInt()})',
        (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);

      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: const ContentWidth(child: Center(child: Text('BODY'))),
          bottomNavigationBar: Container(
            color: Colors.white,
            padding: const EdgeInsets.all(16),
            child: ContentWidth(child: Row(children: const [Expanded(child: Text('BAR'))])),
          ),
        ),
      ));

      final bar = t.getSize(find.ancestor(of: find.text('BAR'), matching: find.byType(Container)).first);
      expect(bar.height, lessThan(120), reason: 'the bottom bar must wrap its content, not fill the screen');
      final body = t.getSize(find.byType(ContentWidth).first);
      expect(body.height, greaterThan(size.height * 0.5), reason: 'the body must keep most of the screen');
      expect(find.text('BODY'), findsOneWidget);
    });
  }

  testWidgets('ContentWidth still fills the page and centres on a tablet', (t) async {
    t.view.physicalSize = const Size(1200, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(
      home: Scaffold(body: ContentWidth(maxWidth: 600, child: ColoredBox(color: Colors.red, child: SizedBox.expand()))),
    ));
    final box = t.getRect(find.byType(ColoredBox).last);
    expect(box.width, 600);
    expect(box.height, greaterThan(700)); // a list / form still gets the full page height
    expect(box.left, 300); // centred
  });
}
