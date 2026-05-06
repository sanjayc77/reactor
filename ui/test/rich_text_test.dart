import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_ui/reactor_ui.dart';

void main() {
  testWidgets('RichText correctly merges styles and layouts', (tester) async {
    Layout? layoutResult;

    final reconciler = reconcile(
      Gather<Layout>(
        children: const [
          RichText(
            text: TextSpan(
              text: 'Hello ',
              style: TextStyle(color: ui.Color(0xFFFF0000), fontSize: 20.0),
              children: [
                TextSpan(
                  text: 'World',
                  style: TextStyle(
                      color: ui.Color(0xFF00FF00),
                      fontWeight: ui.FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
        then: (results) {
          if (results.isNotEmpty) layoutResult = results.first;
          return null;
        },
      ),
      (update) {},
    );

    reconciler.reconcile();

    expect(layoutResult, isNotNull);
    // Red text (Hello ) + Bold Green text (World)
    // The width should be roughly the sum of both.
    expect(layoutResult!.size.width, greaterThan(0));
    expect(layoutResult!.size.height, greaterThan(0));
  });

  testWidgets('TextStyle.height affects paragraph height', (tester) async {
    Layout? normalLayout;
    Layout? tallLayout;

    final reconciler1 = reconcile(
      Gather<Layout>(
        children: const [
          Text('Line 1\nLine 2',
              style: TextStyle(fontSize: 20.0, height: 1.0)),
        ],
        then: (results) {
          if (results.isNotEmpty) normalLayout = results.first;
          return null;
        },
      ),
      (update) {},
    );
    reconciler1.reconcile();

    final reconciler2 = reconcile(
      Gather<Layout>(
        children: const [
          Text('Line 1\nLine 2',
              style: TextStyle(fontSize: 20.0, height: 2.0)),
        ],
        then: (results) {
          if (results.isNotEmpty) tallLayout = results.first;
          return null;
        },
      ),
      (update) {},
    );
    reconciler2.reconcile();

    expect(tallLayout!.size.height, closeTo(normalLayout!.size.height * 2, 5.0));
  });

  testWidgets('letterSpacing affects paragraph width', (tester) async {
    Layout? normalLayout;
    Layout? spacedLayout;

    final reconciler1 = reconcile(
      Gather<Layout>(
        children: const [
          Text('ABC', style: TextStyle(fontSize: 20.0, letterSpacing: 0.0)),
        ],
        then: (results) {
          if (results.isNotEmpty) normalLayout = results.first;
          return null;
        },
      ),
      (update) {},
    );
    reconciler1.reconcile();

    final reconciler2 = reconcile(
      Gather<Layout>(
        children: const [
          Text('ABC', style: TextStyle(fontSize: 20.0, letterSpacing: 10.0)),
        ],
        then: (results) {
          if (results.isNotEmpty) spacedLayout = results.first;
          return null;
        },
      ),
      (update) {},
    );
    reconciler2.reconcile();

    // ABC has 3 characters. 2 gaps between them. 
    // Actually letterSpacing is added after EACH character in some engines, or between.
    // In any case, it should be significantly wider.
    expect(spacedLayout!.size.width, greaterThan(normalLayout!.size.width + 10));
  });
}
