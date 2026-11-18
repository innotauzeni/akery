import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shop_tracker/widgets/inputs.dart';

void main() {
  testWidgets('disposeAfterRoute keeps the controller usable while the dialog animates out',
      (t) async {
    final c = TextEditingController();
    disposeAfterRoute([c]);

    c.text = 'still works right after the dialog closes'; // would throw if disposed now
    await t.pump(const Duration(milliseconds: 300)); // still inside the closing animation
    c.text = 'and during it';

    await t.pump(const Duration(milliseconds: 400)); // animation long finished
    expect(() => c.addListener(() {}), throwsFlutterError); // now it is disposed
  });

  testWidgets('a dialog with an autofocus field closes cleanly, even as the keyboard hides',
      (t) async {
    final c = TextEditingController();
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(
      home: Builder(builder: (context) {
        ctx = context;
        return const Scaffold(body: SizedBox());
      }),
    ));
    addTearDown(t.view.reset);

    final done = showDialog<void>(
      context: ctx,
      builder: (d) => AlertDialog(
        content: TextField(controller: c, autofocus: true),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Close'))],
      ),
    );
    await t.pumpAndSettle();
    t.view.viewInsets = const FakeViewPadding(bottom: 300); // keyboard is up
    await t.pump();

    await t.tap(find.text('Close'));
    await t.pump();
    await done; // returns while the dialog is still animating out
    disposeAfterRoute([c]); // the pattern used everywhere in the app

    t.view.viewInsets = FakeViewPadding.zero; // keyboard hides mid-animation
    await t.pump(const Duration(milliseconds: 30));
    expect(t.takeException(), isNull);
    await t.pumpAndSettle(const Duration(seconds: 1));
    expect(t.takeException(), isNull);
    expect(find.byType(TextField), findsNothing);
  });
}
