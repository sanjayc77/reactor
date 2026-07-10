import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_ui/src/system/layout_traversal.dart';

class OffsetTrigger extends Component {
  final Component overlayChild;
  final void Function(void Function(bool)) onSetShowExposed;
  final void Function(IFiber)? onFiberExposed;

  const OffsetTrigger({
    super.key,
    required this.overlayChild,
    required this.onSetShowExposed,
    this.onFiberExposed,
  });

  @override
  get props => (overlayChild,);

  @override
  Iterable<Component>? render() {
    final (show, setShow) = useState(false);
    onSetShowExposed(setShow);

    onFiberExposed?.call(useFiber());

    return [
      const Render(
        constraints: BoxConstraints(
          minWidth: 30,
          maxWidth: 30,
          minHeight: 30,
          maxHeight: 30,
        ),
        child: null,
      ),
      if (show) Overlay(child: overlayChild),
    ];
  }
}

void main() {
  testWidgets('Layout Registry - Coordinate Traversal and Frame Cleanup', (
    tester,
  ) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(400, 400),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    void Function(bool)? setShow;
    IFiber? exposedTriggerFiber;

    final app = Padding(
      padding: const EdgeInsets.only(left: 45.0, top: 75.0),
      child: Column(
        children: [
          const SizedBox(height: 50),
          OffsetTrigger(
            overlayChild: const SizedBox(
              key: LocalKey('overlay'),
              width: 20,
              height: 20,
            ),
            onSetShowExposed: (setter) => setShow = setter,
            onFiberExposed: (fiber) => exposedTriggerFiber = fiber,
          ),
        ],
      ),
    );

    // 1. Mount the app (overlay is hidden initially)
    view.mount(app, host: host);
    view.renderer.reconcile();

    // 2. Show overlay
    setShow!(true);
    view.renderer.reconcile();

    // The overlay trigger is nested under:
    // Padding (left: 45, top: 75)
    // Column containing:
    //   - SizedBox (height: 50) -> offset (0, 0)
    //   - OffsetTrigger -> offset (0, 50)
    //
    // So the total global offset of the trigger is:
    // Padding offset (45, 75) + SizedBox height (0, 50) = (45, 125)
    expect(view.layout, isNotNull);
    expect(view.layout!.children, isNotNull);
    expect(view.layout!.children!.length, 2);

    final overlayLayout = view.layout!.children![1];

    expect(overlayLayout.size, const ui.Size(20, 20));
    // Overlay is stacked at Offset.zero in Phase 2
    expect(overlayLayout.offset, ui.Offset.zero);

    // Verify getAnchorOffset traversal directly:
    expect(exposedTriggerFiber, isNotNull);
    final globalOffset = getAnchorOffset(view.layout!, exposedTriggerFiber!);
    expect(globalOffset, const ui.Offset(45, 125));

    // 3. Close the overlay
    setShow!(false);
    view.renderer.reconcile();

    expect(view.layout!.children!.length, 1);
  });

  testWidgets('Layout Registry - Manual Population and Traversal', (
    tester,
  ) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(200, 200),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    IFiber? exposedFiber;
    final app = Padding(
      padding: const EdgeInsets.all(25.0),
      child: Render(
        delegate: TestFiberLayoutDelegate(
          (f) => exposedFiber = f,
          const ui.Size(50, 50),
        ),
      ),
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    // The exposedFiber is the child of the Padding.
    // The layout hierarchy of View contains:
    // - Padding layout (25, 25)
    //   - Render layout (0, 0)
    // So the exposedFiber (Render) has offset relative to Padding of (0, 0),
    // and Padding layout has offset (25, 25).
    // Let's compute global offset:
    expect(exposedFiber, isNotNull);
    final offset = getAnchorOffset(view.layout!, exposedFiber!);
    expect(offset, const ui.Offset(25, 25));
  });
  testWidgets(
    'Layout Registry - Offset computation is cached/memoized on identical Layout',
    (tester) async {
      final view = TestView(
        viewId: 0,
        physicalSize: const ui.Size(200, 200),
        devicePixelRatio: 1.0,
      );
      final host = MockHost(view);

      IFiber? exposedFiber;
      final app = Padding(
        padding: const EdgeInsets.all(25.0),
        child: Render(
          delegate: TestFiberLayoutDelegate(
            (f) => exposedFiber = f,
            const ui.Size(50, 50),
          ),
        ),
      );

      view.mount(app, host: host);
      view.renderer.reconcile();

      expect(exposedFiber, isNotNull);
      final fiber = exposedFiber!;

      // First call computes and caches offsets
      final geom1 = LayoutTraversal.getGeometry(fiber);
      expect(geom1, isNotNull);
      expect(geom1!.globalOffset, const ui.Offset(25, 25));
      expect(geom1.size, const ui.Size(50, 50));

      // Second call on the identical layout should retrieve the identical
      // cached object
      final geom2 = LayoutTraversal.getGeometry(fiber);
      expect(geom2, same(geom1));
    },
  );
}

class TestFiberLayoutDelegate extends LayoutDelegate {
  final void Function(IFiber) onFiber;
  final ui.Size size;

  const TestFiberLayoutDelegate(this.onFiber, this.size);

  @override
  get props => (size,);

  @override
  Layout performLayout(BoxConstraints constraints, List<Layout> children) {
    onFiber(useFiber());
    return Layout(size: size);
  }
}
