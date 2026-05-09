import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_ui/reactor_ui.dart';

void main() {
  testWidgets('RichText wraps around a left-positioned exclusion zone',
      (tester) async {
    Layout? richTextLayout;

    // We need to inspect the internal layout state.
    // RichText returns a Render node. Its layout.children contains the
    // Positioned child. Its layout.data contains the paragraphs and their
    // offsets.

    // Actually, the Reconciler returned by 'reconcile' is the top-level one.
    // We can use a Gather to catch the layout result.

    final reconciler = reconcile(
      ContextProvider<BoxConstraints>(
        context: constraintsContext,
        value: const BoxConstraints(maxWidth: 500),
        child: Gather<Layout>(
          children: const [
            RichText(
              text: TextSpan(
                text: 'This is a long sentence that should definitely wrap '
                    'around the exclusion zone if the engine is working '
                    'correctly.',
                style: TextStyle(fontSize: 20.0, height: 1.0),
              ),
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  width: 100,
                  height: 50,
                  child: SizedBox(width: 100, height: 50),
                ),
              ],
            ),
          ],
          then: (results) {
            if (results.isNotEmpty) richTextLayout = results.first;
            return null;
          },
        ),
      ),
      (update) {},
    );

    reconciler.reconcile();

    expect(richTextLayout, isNotNull);

    // The data contains the paragraphs (internal class, but we can inspect it
    // via dynamic)
    dynamic data = richTextLayout!.data;
    final List<(ui.Paragraph, ui.Offset)> paragraphs = data.paragraphs;

    expect(paragraphs.length, greaterThan(1));

    // Line 1 (y=0) should have offsetX >= 100
    expect(paragraphs[0].$2.dx, greaterThanOrEqualTo(100.0));
    expect(paragraphs[0].$2.dy, 0.0);

    // Line 2 (y=20) should have offsetX >= 100
    expect(paragraphs[1].$2.dx, greaterThanOrEqualTo(100.0));
    expect(paragraphs[1].$2.dy, 20.0);

    // Line 3 (y=40) should have offsetX >= 100
    expect(paragraphs[2].$2.dx, greaterThanOrEqualTo(100.0));
    expect(paragraphs[2].$2.dy, 40.0);

    // Line 4 (y=60) should have offsetX = 0 (child height is 50)
    if (paragraphs.length > 3) {
      expect(paragraphs[3].$2.dx, 0.0);
      expect(paragraphs[3].$2.dy, 60.0);
    }
  });
}
