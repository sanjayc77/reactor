import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_text/reactor_text.dart';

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
    expect(layoutResult!.size.width, greaterThan(0));
    expect(layoutResult!.size.height, greaterThan(0));
  });
}
