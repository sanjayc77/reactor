import 'dart:ui' as ui;
import 'package:test/test.dart';
import 'package:reactor_ui/reactor_ui.dart';

int paintCount = 0;
late void Function(ui.Size) updateSize;
late void Function(bool) toggleBake;

class PaintLoggerPainter extends Painter {
  final ui.VoidCallback onDraw;

  const PaintLoggerPainter({
    required this.onDraw,
  });

  @override
  void draw(
      ui.Canvas canvas, ui.Offset offset, Layout layout, ThemeData theme) {
    onDraw();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PaintLoggerPainter && onDraw == other.onDraw);

  @override
  int get hashCode => onDraw.hashCode;
}

class PaintLoggerBox extends StatelessWidget {
  final ui.Size size;
  const PaintLoggerBox(this.size, {super.key});

  @override
  get props => (size,);

  @override
  Component? build() {
    final constraints = useContext(constraintsContext);
    final finalSize = constraints.constrain(size);

    return Render(
      constraints: BoxConstraints.tight(finalSize),
      measure: (children) => Layout(
        size: finalSize,
        painter: PaintLoggerPainter(
          onDraw: () {
            paintCount++;
          },
        ),
      ),
    );
  }
}

class TestApp extends Component {
  const TestApp({super.key});

  @override
  Iterable<Component>? render() {
    final (size, setSize) = useState<ui.Size>(const ui.Size(100, 100));
    final (baked, setBaked) = useState<bool>(true);

    updateSize = (newSize) => setSize(newSize);
    toggleBake = (val) => setBaked(val);

    final childBox = PaintLoggerBox(size);

    if (baked) {
      return [RepaintBoundary(child: childBox)];
    } else {
      return [childBox];
    }
  }
}

class NonMemoizedBox extends Component {
  final ui.Size size;
  const NonMemoizedBox(this.size);

  @override
  Iterable<Component>? render() {
    return [
      Render(
        constraints: BoxConstraints.tight(size),
        measure: (children) => Layout(
          size: size,
          painter: PaintLoggerPainter(
            onDraw: () {
              paintCount++;
            },
          ),
        ),
      )
    ];
  }
}

class TestAppNonMemoized extends Component {
  const TestAppNonMemoized({super.key});

  @override
  Iterable<Component>? render() {
    final (count, setCount) = useState<int>(0);
    triggerRebuild = () => setCount(count + 1);

    return const [
      RepaintBoundary(
        child: NonMemoizedBox(ui.Size(100, 100)),
      )
    ];
  }
}

late void Function() triggerRebuild;

void main() {
  setUp(() {
    paintCount = 0;
  });

  test(
      'RepaintBoundary caches the picture and bypasses child paint on '
      'identical layout', () {
    Layout? result;

    final reconciler = reconcile(
      Gather<Layout>(
        children: const [
          TestApp(),
        ],
        then: (results) {
          if (results.isNotEmpty) {
            result = results.last;
          }
          return null;
        },
      ),
    );

    // 1. First reconciliation and paint
    reconciler.reconcile();

    expect(result, isNotNull);
    // Preserves children but instructs painter to skip them
    expect(result!.children, isNotNull);
    expect(result!.children!.length, 1);
    expect(result!.paintChildren, isFalse);
    expect(result!.draw, isNotNull); // Has the canvas.drawPicture callback
    expect(paintCount, 1); // Recorded exactly once

    // 2. Perform a second reconciliation pass (app state update,
    // but child layout size unchanged)
    updateSize(const ui.Size(100, 100));
    reconciler.reconcile();

    // Verify paint count remains 1 because child layout was identical
    // and we used cached picture
    expect(paintCount, 1);
  });

  test(
      'RepaintBoundary invalidates and re-records when child layout changes',
      () {
    Layout? result;

    final reconciler = reconcile(
      Gather<Layout>(
        children: const [
          TestApp(),
        ],
        then: (results) {
          if (results.isNotEmpty) {
            result = results.last;
          }
          return null;
        },
      ),
    );

    // 1. Initial build
    reconciler.reconcile();
    expect(paintCount, 1);
    expect(result!.size, const ui.Size(100, 100));

    // 2. Change child size (forces child layout reference change)
    updateSize(const ui.Size(150, 150));
    reconciler.reconcile();

    // Verify paint count increased to 2 because we re-recorded the new layout
    expect(paintCount, 2);
    expect(result!.size, const ui.Size(150, 150));
  });

  test('RepaintBoundary correct rendering layout geometry flow', () {
    Layout? result;

    final reconciler = reconcile(
      Gather<Layout>(
        children: const [
          TestApp(),
        ],
        then: (results) {
          if (results.isNotEmpty) {
            result = results.last;
          }
          return null;
        },
      ),
    );

    reconciler.reconcile();
    expect(result!.size.width, 100);
    expect(result!.size.height, 100);
  });

  test(
      'RepaintBoundary hits cache when child layout is new but value-equal',
      () {
    Layout? result;

    final reconciler = reconcile(
      Gather<Layout>(
        children: const [
          TestAppNonMemoized(),
        ],
        then: (results) {
          if (results.isNotEmpty) {
            result = results.last;
          }
          return null;
        },
      ),
    );

    // 1. Initial build and paint
    reconciler.reconcile();
    expect(paintCount, 1);
    expect(result, isNotNull);

    // 2. Trigger parent rebuild (forces NonMemoizedBox to rebuild
    //    and recreate layout)
    triggerRebuild();
    reconciler.reconcile();

    // Paint count should still be 1 because the new layout is value-equal
    expect(paintCount, 1);
  });

  test('RepaintBoundary preserves children and allows hit-testing', () {
    Layout? result;

    final reconciler = reconcile(
      Gather<Layout>(
        children: const [
          RepaintBoundary(
            child: PaintLoggerBox(ui.Size(100, 100)),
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

    reconciler.reconcile();
    expect(result, isNotNull);

    // Verify children are present in the layout tree
    expect(result!.children, isNotNull);
    expect(result!.children!.length, 1);

    // Hit-test at center (50, 50)
    final path = <HitEntry>[];
    final hit = result!.hitTest(const ui.Offset(50, 50), path);
    expect(hit, isTrue);

    // Path should contain both the RepaintBoundary's layout and
    // the child's layout.
    expect(path.length, 2);
    expect(path[0].layout.painter, isA<PaintLoggerPainter>());
    expect(path[1].layout.painter, isA<RepaintBoundaryPainter>());
  });

  test(
      'RepaintBoundary preserves children for global offset '
      'coordinate tracking', () {
    Layout? result;
    late Fiber appFiber;

    final reconciler = reconcile(
      Gather<Layout>(
        children: [
          Render(
            measure: (results) => Layout(
              size: const ui.Size(500, 500),
              children: results,
            ),
            child: RepaintBoundary(
              child: Builder(
                builder: () {
                  appFiber = useFiber() as Fiber;
                  return const PaintLoggerBox(ui.Size(100, 100));
                },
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

    reconciler.reconcile();
    expect(result, isNotNull);

    // Compute offsets
    final offsets = getAnchorOffset(result!, appFiber);
    expect(offsets, const ui.Offset(0, 0));
  });
}
