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

  test('TextEngine.prepareRichAsync prepares text asynchronously in an isolate', () async {
    final text = const TextSpan(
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
    );
    final rootStyle = TextStyle.fallback();

    final prepared = await TextEngine.prepareRichAsync(text, rootStyle);

    expect(prepared, isNotNull);
    expect(prepared.enginePrepared.segments, contains('Hello'));
    expect(prepared.enginePrepared.segments, contains('World'));
    expect(prepared.segmentStyles.length, equals(prepared.enginePrepared.segments.length));
  });

  testWidgets('RichText correctly slices text using startLine and maxLines', (tester) async {
    Layout? layoutResult;

    final reconciler = reconcile(
      Gather<Layout>(
        children: const [
          SizedBox(
            width: 80.0,
            child: RichText(
              sync: true,
              startLine: 1,
              maxLines: 1,
              text: TextSpan(
                text: 'WordOne WordTwo WordThree',
                style: TextStyle(fontSize: 20.0, height: 1.0),
              ),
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
    
    // Walk down through SizedBox layout to get the nested RichText layout.
    var richTextLayout = layoutResult!;
    if (richTextLayout.children != null && richTextLayout.children!.isNotEmpty) {
      richTextLayout = richTextLayout.children!.first;
    }

    final painter = richTextLayout.painter as RichTextPainter;

    expect(painter.paragraphs.length, equals(1));
    expect(richTextLayout.size.height, equals(20.0));
  });

  testWidgets('RichText correctly flows text into multiple columns', (tester) async {
    Layout? layoutResult;

    final reconciler = reconcile(
      Gather<Layout>(
        children: const [
          SizedBox(
            width: 200.0,
            height: 40.0,
            child: RichText(
              sync: true,
              columns: 2,
              columnGap: 10.0,
              columnHeight: 20.0,
              text: TextSpan(
                text: 'FirstColumnText SecondColumnText ThirdColumnText',
                style: TextStyle(fontSize: 10.0, height: 1.0),
              ),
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
    var richTextLayout = layoutResult!.children!.first;
    final painter = richTextLayout.painter as RichTextPainter;

    // Col 0: dx = 0.0
    // Col 1: dx = 95 + 10 = 105.0
    final hasSecondColumnLines = painter.paragraphs.any((p) => p.$2.dx >= 105.0);
    expect(hasSecondColumnLines, isTrue);
  });

  testWidgets('RichText correctly applies shape inclusion', (tester) async {
    final path = ui.Path()
      ..addRect(const ui.Rect.fromLTWH(50, 0, 100, 100));

    Layout? layoutResult;

    final reconciler = reconcile(
      Gather<Layout>(
        children: [
          SizedBox(
            width: 200.0,
            child: RichText(
              sync: true,
              shape: path,
              text: const TextSpan(
                text: 'Hello World Hello World Hello World Hello World',
                style: TextStyle(fontSize: 10.0, height: 1.0),
              ),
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
    var richTextLayout = layoutResult!.children!.first;
    final painter = richTextLayout.painter as RichTextPainter;

    for (final p in painter.paragraphs) {
      final offset = p.$2;
      expect(offset.dx, greaterThanOrEqualTo(50.0 - 0.1));
    }
  });

  testWidgets('RichText correctly excludes custom child shapes', (tester) async {
    final childPath = ui.Path()
      ..addRect(const ui.Rect.fromLTWH(0, 0, 60, 30));

    Layout? layoutResult;

    final reconciler = reconcile(
      Gather<Layout>(
        children: [
          SizedBox(
            width: 200.0,
            child: RichText(
              sync: true,
              text: const TextSpan(
                text: 'LineOne LineTwo LineThree LineFour LineFive',
                style: TextStyle(fontSize: 10.0, height: 1.0),
              ),
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  width: 60,
                  height: 30,
                  child: TestShapeComponent(
                    shape: childPath,
                    size: const ui.Size(60, 30),
                  ),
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
    var richTextLayout = layoutResult!.children!.first;
    final painter = richTextLayout.painter as RichTextPainter;

    for (final p in painter.paragraphs) {
      final offset = p.$2;
      if (offset.dy < 30.0) {
        expect(offset.dx, greaterThanOrEqualTo(60.0 - 0.1));
      }
    }
  });

  testWidgets('RichText correctly shrinkwraps width', (tester) async {
    Layout? layoutResult;

    final reconciler = reconcile(
      Gather<Layout>(
        children: const [
          SizedBox(
            width: 500.0,
            child: RichText(
              sync: true,
              shrinkWrap: true,
              text: TextSpan(
                text: 'Short',
                style: TextStyle(fontSize: 20.0, height: 1.0),
              ),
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
    var richTextLayout = layoutResult!.children!.first;
    expect(richTextLayout.size.width, lessThan(450.0));
    expect(richTextLayout.size.width, greaterThan(0.0));
  });

  testWidgets('RichText layout width respects shrinkWrap flag', (tester) async {
    Layout? layoutResultFalse;
    Layout? layoutResultTrue;

    // 1. shrinkWrap = false
    final reconcilerFalse = reconcile(
      Gather<Layout>(
        children: const [
          SizedBox(
            width: 500.0,
            child: RichText(
              sync: true,
              shrinkWrap: false,
              text: TextSpan(
                text: 'Short',
                style: TextStyle(fontSize: 20.0, height: 1.0),
              ),
            ),
          ),
        ],
        then: (results) {
          if (results.isNotEmpty) layoutResultFalse = results.first;
          return null;
        },
      ),
      (update) {},
    );
    reconcilerFalse.reconcile();

    // 2. shrinkWrap = true
    final reconcilerTrue = reconcile(
      Gather<Layout>(
        children: const [
          SizedBox(
            width: 500.0,
            child: RichText(
              sync: true,
              shrinkWrap: true,
              text: TextSpan(
                text: 'Short',
                style: TextStyle(fontSize: 20.0, height: 1.0),
              ),
            ),
          ),
        ],
        then: (results) {
          if (results.isNotEmpty) layoutResultTrue = results.first;
          return null;
        },
      ),
      (update) {},
    );
    reconcilerTrue.reconcile();

    expect(layoutResultFalse, isNotNull);
    expect(layoutResultTrue, isNotNull);

    var richTextFalse = layoutResultFalse!.children!.first;
    var richTextTrue = layoutResultTrue!.children!.first;

    // With shrinkWrap: false, it should take the full constraints.maxWidth
    expect(richTextFalse.size.width, equals(500.0));

    // With shrinkWrap: true, it should shrink-wrap to the actual text content width
    expect(richTextTrue.size.width, lessThan(500.0));
    expect(richTextTrue.size.width, greaterThan(0.0));
  });
}

class TestShapeComponent extends StatelessWidget {
  final ui.Path shape;
  final ui.Size size;

  const TestShapeComponent({super.key, required this.shape, required this.size});

  @override
  get props => (shape, size);

  @override
  Component? build() {
    return Render(
      delegate: TestShapeLayoutDelegate(shape, size),
    );
  }
}

class TestShapeLayoutDelegate extends LayoutDelegate {
  final ui.Path shape;
  final ui.Size size;

  const TestShapeLayoutDelegate(this.shape, this.size);

  @override
  get props => (shape, size);

  @override
  Layout performLayout(BoxConstraints constraints, List<Layout> children) {
    return Layout(
      size: size,
      shape: shape,
    );
  }
}
