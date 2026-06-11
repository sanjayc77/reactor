import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_ui/src/system/layout_traversal.dart';

class TestHoverBox extends Component {
  final void Function(IFiber fiber) onExposed;
  const TestHoverBox(this.onExposed, {super.key});
  @override
  get props => const ();
  @override
  Iterable<Component>? render() {
    onExposed(useFiber());
    final (showTooltip, _) = useState(true);
    return [
      GestureDetector(
        onTap: () {},
        child: const SizedBox(width: 100, height: 100),
      ),
      if (showTooltip)
        const Overlay(
          position: .relative(
            localOffset: ui.Offset(10, 10),
            overlayAlignment: Alignment.topLeft,
          ),
          child: SizedBox(width: 50, height: 30),
        ),
    ];
  }
}

class TestCycleBox extends Component {
  final void Function(IFiber fiber) onExposed;
  const TestCycleBox(this.onExposed, {super.key});
  @override
  get props => const ();
  @override
  Iterable<Component>? render() {
    onExposed(useFiber());
    final (showDropdown, _) = useState(true);
    return [
      GestureDetector(
        onTap: () {},
        child: const SizedBox(width: 80, height: 80),
      ),
      if (showDropdown) ...[
        Overlay(
          child: GestureDetector(onTap: () {}, child: const SizedBox.expand()),
        ),
        Overlay(
          position: const .anchored(
            anchorAlignment: .center,
            overlayAlignment: .topLeft,
            collisionBehavior: CollisionBehavior.flipFit,
          ),
          child: GestureDetector(
            onTap: () {},
            child: const SizedBox(width: 130, height: 60),
          ),
        ),
      ],
    ];
  }
}

class WrapperComponent extends Component {
  final Component child;
  const WrapperComponent({super.key, required this.child});

  @override
  get props => (child,);

  @override
  Iterable<Component>? render() => [child];
}

class ExposureWidget extends Component {
  final void Function(IFiber fiber) onFiberExposed;

  const ExposureWidget({super.key, required this.onFiberExposed});

  @override
  get props => const ();

  @override
  Iterable<Component>? render() {
    onFiberExposed(useFiber());
    return [const SizedBox(width: 40, height: 40)];
  }
}

void main() {
  testWidgets('LayoutTraversal - Path Resolution and Deduplication', (
    tester,
  ) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(400, 400),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    IFiber? exposedFiber;
    final app = Padding(
      padding: const EdgeInsets.all(20),
      child: WrapperComponent(
        child: ExposureWidget(onFiberExposed: (fiber) => exposedFiber = fiber),
      ),
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    expect(exposedFiber, isNotNull);

    final path = LayoutTraversal.getPositionedLayoutPath(exposedFiber!);
    expect(path.length, 3); // Only Padding and Render nodes plus root

    final leafLayout = path[0];
    final parentLayout = path[1];

    expect(leafLayout.size, const ui.Size(40, 40));
    // Padding adds 20 on all sides to 40x40 child
    expect(parentLayout.size, const ui.Size(80, 80));
  });

  testWidgets('LayoutTraversal - foldUp and foldDown', (tester) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(400, 400),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    IFiber? exposedFiber;
    final app = Padding(
      padding: const EdgeInsets.only(left: 10, top: 15),
      child: SizedBox(
        width: 100,
        height: 100,
        child: Padding(
          padding: const EdgeInsets.only(left: 5, top: 5),
          child: ExposureWidget(
            onFiberExposed: (fiber) => exposedFiber = fiber,
          ),
        ),
      ),
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    expect(exposedFiber, isNotNull);

    // foldUp should sum offsets bottom-up
    final accumulatedOffset = LayoutTraversal.foldUp<ui.Offset>(
      start: exposedFiber!,
      initialValue: ui.Offset.zero,
      combine: (current, layoutNode) => current + layoutNode.offset,
    );

    // Parent Padding (10, 15) + Child Padding (5, 5) = (15, 20)
    expect(accumulatedOffset, const ui.Offset(15, 20));
  });

  testWidgets('LayoutTraversal - getGeometry caching and invalidation', (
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
      padding: const EdgeInsets.all(10),
      child: ExposureWidget(onFiberExposed: (fiber) => exposedFiber = fiber),
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    final fiber = exposedFiber!;
    final geom1 = LayoutTraversal.getGeometry(fiber);
    expect(geom1, isNotNull);
    expect(geom1!.globalOffset, const ui.Offset(10, 10));
    expect(geom1.size, const ui.Size(40, 40));

    // Calling again on same layout should return cached geometry
    final geom2 = LayoutTraversal.getGeometry(fiber);
    expect(geom2, same(geom1));
  });

  testWidgets('LayoutTraversal - Gallery LayoutBasicsView simulation', (
    tester,
  ) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(400, 400),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    IFiber? hoverFiber;
    IFiber? cycleFiber;

    final app = Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            TestHoverBox((f) => hoverFiber = f),
            const SizedBox(width: 120, height: 120),
            TestCycleBox((f) => cycleFiber = f),
          ],
        ),
        const SizedBox(height: 200),
      ],
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    expect(hoverFiber, isNotNull);
    expect(cycleFiber, isNotNull);

    final hoverGeom = LayoutTraversal.getGeometry(hoverFiber!);
    final cycleGeom = LayoutTraversal.getGeometry(cycleFiber!);

    print('HOVER GEOM: ${hoverGeom?.globalOffset}');
    print('CYCLE GEOM: ${cycleGeom?.globalOffset}');

    expect(hoverGeom, isNotNull);
    // 25 left spacing, 10 vertical centering offset in Row
    // (Row height 120, Hover height 100)
    expect(hoverGeom!.globalOffset, const ui.Offset(25, 10));
    expect(hoverGeom.size, const ui.Size(100, 100));

    expect(cycleGeom, isNotNull);
    // 295 left, 20 vertical centering offset in Row
    // (Row height 120, Cycle height 80)
    expect(cycleGeom!.globalOffset, const ui.Offset(295, 20));
    expect(cycleGeom.size, const ui.Size(80, 80));
  });

  testWidgets(
      'LayoutTraversal - getGeometry during component render '
      'throws AssertionError', (
    tester,
  ) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(200, 200),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    AssertionError? capturedError;
    final app = IllegalQueryComponent(
      onError: (error) => capturedError = error,
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    expect(capturedError, isNotNull);
    expect(
      capturedError!.message.toString(),
      contains('LayoutTraversal.getGeometry() cannot be called during a'),
    );
  });

  testWidgets('LayoutTraversal - getGeometry caches intermediate path fibers', (
    tester,
  ) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(400, 400),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    IFiber? exposedFiber;
    final app = Padding(
      padding: const EdgeInsets.all(20),
      child: ExposureWidget(onFiberExposed: (fiber) => exposedFiber = fiber),
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    final fiber = exposedFiber!;
    final path = LayoutTraversal.getPositionedLayoutPath(fiber);
    expect(path.length, 3); // leaf, padding, root

    final paddingRenderFiber = path[1].fiber!;

    // Query geometry for the leaf fiber. This should also cache
    // paddingRenderFiber.
    final leafGeom = LayoutTraversal.getGeometry(fiber);
    expect(leafGeom, isNotNull);

    // Now query the parent padding fiber. It should return the cached
    // LayoutGeometry.
    final parentGeom = LayoutTraversal.getGeometry(paddingRenderFiber);
    expect(parentGeom, isNotNull);
    expect(parentGeom!.globalOffset, ui.Offset.zero);
    expect(parentGeom.size, const ui.Size(80, 80));

    // A second query should return the exact same cached instance.
    final parentGeom2 = LayoutTraversal.getGeometry(paddingRenderFiber);
    expect(parentGeom2, same(parentGeom));
  });
}

class IllegalQueryComponent extends Component {
  final void Function(AssertionError? error) onError;
  const IllegalQueryComponent({super.key, required this.onError});

  @override
  get props => const ();

  @override
  Iterable<Component>? render() {
    final fiber = useFiber();
    try {
      LayoutTraversal.getGeometry(fiber);
    } on AssertionError catch (e) {
      onError(e);
    }
    return const [SizedBox(width: 50, height: 50)];
  }
}
