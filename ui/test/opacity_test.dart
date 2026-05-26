import 'dart:ui';
import 'package:test/test.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_ui/src/system/layout_system.dart';

void main() {
  test('Opacity multiplies correctly via context', () {
    Layout? result;

    final root = ContextProvider(
      context: constraintsContext,
      value: const BoxConstraints(maxWidth: 100, maxHeight: 100),
      child: Gather<Layout>(
        children: const [
          Opacity(
            opacity: 0.5,
            child: Opacity(
              opacity: 0.5,
              child: SizedBox(width: 50, height: 50),
            ),
          ),
        ],
        then: (results) {
          if (results.isNotEmpty) {
            result = results.last;
          }
          return null;
        },
      ),
    );

    reconcile(root).reconcile();

    expect(result, isNotNull);
    // The SizedBox uses Render internally, which now reads the cumulative
    // opacity.
    expect(result!.opacity, closeTo(0.25, 0.001));
    expect(result!.isLayer, isFalse); // Default path should not use a layer
    expect(result!.size, const Size(50, 50));
  });

  test('Opacity can opt-in to a Composition Layer', () {
    Layout? result;

    final root = ContextProvider(
      context: constraintsContext,
      value: const BoxConstraints(maxWidth: 100, maxHeight: 100),
      child: Gather<Layout>(
        children: const [
          Opacity(
            opacity: 0.5,
            useLayer: true,
            child: SizedBox(width: 50, height: 50),
          ),
        ],
        then: (results) {
          if (results.isNotEmpty) {
            result = results.last;
          }
          return null;
        },
      ),
    );

    reconcile(root).reconcile();

    expect(result, isNotNull);
    // When useLayer is true, Opacity uses a Render widget with isLayer: true.
    expect(result!.opacity, closeTo(0.5, 0.001));
    expect(result!.isLayer, isTrue);
  });

  test('Opacity collapses correctly with intermediate components', () {
    Layout? result;

    final root = ContextProvider(
      context: constraintsContext,
      value: const BoxConstraints(maxWidth: 100, maxHeight: 100),
      child: Gather<Layout>(
        children: const [
          Opacity(
            opacity: 0.8,
            child: Padding(
              padding: EdgeInsets.all(10),
              child: Opacity(
                opacity: 0.5,
                child: SizedBox(width: 50, height: 50),
              ),
            ),
          ),
        ],
        then: (results) {
          if (results.isNotEmpty) {
            result = results.last;
          }
          return null;
        },
      ),
    );

    reconcile(root).reconcile();

    expect(result, isNotNull);
    // Padding uses Render internally. It will read 0.8 from context.
    expect(result!.opacity, closeTo(0.8, 0.001));

    // its child is the Layout from SizedBox, which reads (0.8 * 0.5) = 0.4
    final childResult = result!.children!.first;
    expect(childResult.opacity, closeTo(0.4, 0.001));
  });

  test('Zero opacity skips painting', () {
    bool drawCalled = false;
    Layout? layoutResult;

    final root = ContextProvider(
      context: constraintsContext,
      value: const BoxConstraints(maxWidth: 100, maxHeight: 100),
      child: Gather<Layout>(
        children: [
          Opacity(
            opacity: 0.0,
            child: Render(
              measure: (children) => Layout(
                size: const Size(10, 10),
                painter: TestOpacityPainter(
                  onDraw: () {
                    drawCalled = true;
                  },
                ),
              ),
            ),
          ),
        ],
        then: (results) {
          layoutResult = results.last;
          return null;
        },
      ),
    );

    final reconciler = reconcile(root);
    reconciler.reconcile();

    expect(layoutResult, isNotNull);

    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);

    LayoutSystem.paintNode(
      canvas,
      Offset.zero,
      layoutResult!,
      ThemeData.light(),
    );

    expect(drawCalled, isFalse);
  });

  test('Layer forces saveLayer even with 1.0 opacity', () {
    Layout? result;

    final root = ContextProvider(
      context: constraintsContext,
      value: const BoxConstraints(maxWidth: 100, maxHeight: 100),
      child: Gather<Layout>(
        children: const [
          Layer(
            opacity: 1.0,
            child: SizedBox(width: 50, height: 50),
          ),
        ],
        then: (results) {
          result = results.last;
          return null;
        },
      ),
    );

    reconcile(root).reconcile();

    expect(result, isNotNull);
    expect(result!.isLayer, isTrue);
    expect(result!.opacity, equals(1.0));
  });
}

class TestOpacityPainter extends Painter {
  final void Function() onDraw;

  const TestOpacityPainter({required this.onDraw});

  @override
  void draw(Canvas canvas, Offset offset, Layout layout, ThemeData theme) {
    onDraw();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TestOpacityPainter && onDraw == other.onDraw);

  @override
  int get hashCode => onDraw.hashCode;
}
