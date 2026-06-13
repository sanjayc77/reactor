// ignore_for_file: invalid_use_of_internal_member
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_text/reactor_text.dart';

void main() {
  testWidgets('RichText wraps around a left-positioned exclusion zone',
      (tester) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(500, 600),
      devicePixelRatio: 1.0,
    );
    final mockHost = MockHost(view);

    final app = const RichText(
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
    );

    view.mount(app, host: mockHost);
    final renderer = view.renderer;
    renderer.reconcile();

    var richTextLayout = view.lastRenderedLayout;
    expect(richTextLayout, isNotNull);

    // If the root layout is from OverlaySystem, walk down to the actual app layout.
    if (richTextLayout!.painter == null &&
        richTextLayout.children != null &&
        richTextLayout.children!.isNotEmpty) {
      richTextLayout = richTextLayout.children!.first;
    }

    // The layout contains the paragraphs directly
    final paragraphs = (richTextLayout!.painter as RichTextPainter).paragraphs;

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
