import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_ui/reactor_ui.dart';

class TestApp extends Component {
  final Component overlayChild;
  final void Function(void Function(bool)) onSetShowExposed;

  const TestApp({
    super.key,
    required this.overlayChild,
    required this.onSetShowExposed,
  });

  @override
  get props => (overlayChild,);

  @override
  Iterable<Component>? render() {
    final (show, setShow) = useState(false);
    onSetShowExposed(setShow);

    return [
      const SizedBox(width: 100, height: 100),
      if (show) Overlay(child: overlayChild),
    ];
  }
}

class InnerAnchor extends Component {
  final Component overlayChild;
  final OverlayPosition position;
  final bool show;
  final ui.Size size;

  const InnerAnchor({
    super.key,
    required this.overlayChild,
    required this.position,
    required this.show,
    required this.size,
  });

  @override
  get props => (overlayChild, position, show, size);

  @override
  Iterable<Component>? render() {
    return [
      SizedBox(width: size.width, height: size.height),
      if (show) Overlay(position: position, child: overlayChild),
    ];
  }
}

class CycleBoxLikeAnchor extends Component {
  final Component overlayChild;
  final OverlayPosition position;
  final void Function(void Function(bool)) onSetShowExposed;

  const CycleBoxLikeAnchor({
    super.key,
    required this.overlayChild,
    required this.position,
    required this.onSetShowExposed,
  });

  @override
  get props => (overlayChild, position);

  @override
  Iterable<Component>? render() {
    final (show, setShow) = useState(false);
    onSetShowExposed(setShow);

    return [
      const GestureDetector(child: SizedBox(width: 40, height: 30)),
      if (show) Overlay(position: position, child: overlayChild),
    ];
  }
}

class GenericOverlayApp extends Component {
  final Component overlayChild;
  final OverlayPosition position;
  final void Function(void Function(bool)) onSetShowExposed;
  final EdgeInsets padding;
  final ui.Size anchorSize;
  final ui.Size viewportSize;

  const GenericOverlayApp({
    super.key,
    required this.overlayChild,
    required this.position,
    required this.onSetShowExposed,
    this.padding = const EdgeInsets.all(0),
    this.anchorSize = const ui.Size(40, 30),
    this.viewportSize = const ui.Size(400, 400),
  });

  @override
  get props => (overlayChild, position, padding, anchorSize, viewportSize);

  @override
  Iterable<Component>? render() {
    final (show, setShow) = useState(false);
    onSetShowExposed(setShow);

    return [
      SizedBox(
        width: viewportSize.width,
        height: viewportSize.height,
        child: Padding(
          padding: padding,
          child: InnerAnchor(
            overlayChild: overlayChild,
            position: position,
            show: show,
            size: anchorSize,
          ),
        ),
      ),
    ];
  }
}

void main() {
  testWidgets('Overlay System - Capture, Stack, and Teardown', (tester) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(200, 200),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    void Function(bool)? setShow;

    final app = TestApp(
      overlayChild: const SizedBox(
        key: .local('overlay'),
        width: 50,
        height: 50,
      ),
      onSetShowExposed: (setter) => setShow = setter,
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    expect(view.layout, isNotNull);
    expect(view.layout!.children, isNotNull);
    expect(view.layout!.children!.length, 1);

    setShow!(true);
    view.renderer.reconcile();

    expect(view.layout!.children!.length, 2);
    final overlayLayout = view.layout!.children![1];
    expect(overlayLayout.size, const ui.Size(50, 50));
    expect(overlayLayout.offset, ui.Offset.zero);

    setShow!(false);
    view.renderer.reconcile();

    expect(view.layout!.children!.length, 1);
  });

  testWidgets('Overlay System - ViewportPosition alignment', (tester) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(400, 400),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    void Function(bool)? setShow;

    final app = GenericOverlayApp(
      overlayChild: const SizedBox(width: 100, height: 80),
      viewportSize: const ui.Size(400, 400),
      position: const ViewportPosition(alignment: Alignment.center),
      onSetShowExposed: (setter) => setShow = setter,
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    setShow!(true);
    view.renderer.reconcile();

    expect(view.layout!.children!.length, 2);
    final overlayLayout = view.layout!.children![1];
    expect(overlayLayout.size, const ui.Size(100, 80));
    // Center alignment on 400x400 viewport: (400-100)/2 = 150, (400-80)/2 = 160
    expect(overlayLayout.offset, const ui.Offset(150, 160));
  });

  testWidgets('Overlay System - AbsolutePosition placement', (tester) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(400, 400),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    void Function(bool)? setShow;

    final app = GenericOverlayApp(
      overlayChild: const SizedBox(width: 60, height: 40),
      viewportSize: const ui.Size(400, 400),
      position: const AbsolutePosition(
        globalPosition: ui.Offset(120, 130),
        overlayAlignment: Alignment.center,
      ),
      onSetShowExposed: (setter) => setShow = setter,
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    setShow!(true);
    view.renderer.reconcile();

    expect(view.layout!.children!.length, 2);
    final overlayLayout = view.layout!.children![1];
    expect(overlayLayout.size, const ui.Size(60, 40));
    // Absolute position (120, 130) aligned to overlay center:
    // x = 120 - 0.5 * 60 = 90
    // y = 130 - 0.5 * 40 = 110
    expect(overlayLayout.offset, const ui.Offset(90, 110));
  });

  testWidgets('Overlay System - AnchoredPosition alignment without collision', (
    tester,
  ) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(400, 400),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    void Function(bool)? setShow;

    final app = GenericOverlayApp(
      overlayChild: const SizedBox(width: 60, height: 40),
      padding: const EdgeInsets.fromLTRB(50, 60, 0, 0),
      anchorSize: const ui.Size(40, 30),
      viewportSize: const ui.Size(400, 400),
      position: const AnchoredPosition(
        anchorAlignment: Alignment.bottomLeft,
        overlayAlignment: Alignment.topLeft,
        offset: ui.Offset(0, 5),
      ),
      onSetShowExposed: (setter) => setShow = setter,
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    setShow!(true);
    view.renderer.reconcile();

    expect(view.layout!.children!.length, 2);
    final overlayLayout = view.layout!.children![1];
    // Anchor global offset: (50, 60), size: 40x30.
    // anchorPoint = (50, 60) + bottomLeft(0, 30) = (50, 90).
    // overlayPoint = topLeft(0, 0) of 60x40 = (0, 0).
    // offset = (0, 5).
    // target = (50, 90) - (0, 0) + (0, 5) = (50, 95).
    expect(overlayLayout.offset, const ui.Offset(50, 95));
  });

  testWidgets('Overlay System - RelativeOffsetPosition alignment', (
    tester,
  ) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(400, 400),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    void Function(bool)? setShow;

    final app = GenericOverlayApp(
      overlayChild: const SizedBox(width: 50, height: 30),
      padding: const EdgeInsets.fromLTRB(60, 70, 0, 0),
      viewportSize: const ui.Size(400, 400),
      position: const RelativeOffsetPosition(
        localOffset: ui.Offset(10, 15),
        overlayAlignment: Alignment.center,
        offset: ui.Offset(5, 5),
      ),
      onSetShowExposed: (setter) => setShow = setter,
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    setShow!(true);
    view.renderer.reconcile();

    expect(view.layout!.children!.length, 2);
    final overlayLayout = view.layout!.children![1];
    // Anchor global offset: (60, 70).
    // anchorPoint = (60, 70) + localOffset(10, 15) = (70, 85).
    // overlayPoint = center(25, 15) of 50x30.
    // target = (70, 85) - (25, 15) + offset(5, 5) = (50, 75).
    expect(overlayLayout.offset, const ui.Offset(50, 75));
  });

  testWidgets('Overlay System - Collision Shift behavior', (tester) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(200, 200),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    void Function(bool)? setShow;

    final app = GenericOverlayApp(
      overlayChild: const SizedBox(width: 50, height: 50),
      viewportSize: const ui.Size(200, 200),
      position: const AbsolutePosition(
        globalPosition: ui.Offset(180, 180),
        overlayAlignment: Alignment.topLeft,
        collisionBehavior: CollisionBehavior.shift,
      ),
      onSetShowExposed: (setter) => setShow = setter,
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    setShow!(true);
    view.renderer.reconcile();

    expect(view.layout!.children!.length, 2);
    final overlayLayout = view.layout!.children![1];
    // Unconstrained placement would be (180, 180) to (230, 230).
    // Shifted to fit in 200x200 viewport: (200-50, 200-50) = (150, 150).
    expect(overlayLayout.offset, const ui.Offset(150, 150));
  });

  testWidgets('Overlay System - Collision Flip behavior', (tester) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(200, 200),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    void Function(bool)? setShow;

    // Anchor is at (100, 150), size 40x30.
    // Bottom edge of anchor is at y=180.
    // Overlay size is 50x50.
    // Alignment bottomLeft (0, 1) and overlay topLeft (0, 0)
    // would put overlay at y=180.
    // Overlay bottom edge would be at 180+50 = 230, overflowing viewport.
    // Vertical flip puts anchor at topLeft (0, 0) -> y=150,
    // and overlay at bottomLeft (0, 1) -> height 50,
    // so overlay top Y = 150 - 50 = 100.
    final app = GenericOverlayApp(
      overlayChild: const SizedBox(width: 50, height: 50),
      padding: const EdgeInsets.fromLTRB(100, 150, 0, 0),
      anchorSize: const ui.Size(40, 30),
      viewportSize: const ui.Size(200, 200),
      position: const AnchoredPosition(
        anchorAlignment: Alignment.bottomLeft,
        overlayAlignment: Alignment.topLeft,
        collisionBehavior: CollisionBehavior.flip,
      ),
      onSetShowExposed: (setter) => setShow = setter,
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    setShow!(true);
    view.renderer.reconcile();

    expect(view.layout!.children!.length, 2);
    final overlayLayout = view.layout!.children![1];
    expect(overlayLayout.offset.dy, 100);
  });

  testWidgets('Overlay System - Collision FlipFit behavior', (tester) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(200, 200),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    void Function(bool)? setShow;

    // Viewport: 200x200.
    // Anchor is at (180, 170), size 40x30.
    // Bottom edge is at y=200.
    // X goes from 180 to 220.
    // Overlay is 50x50.
    // Bottom overflow forces vertical flip: flippedY = 170 - 50 = 120.
    // Right overflow: X = 180.
    // Horizontal flip: flippedAnchorX = 1.0 (bottomRight) -> 180+40 = 220.
    // flippedOverlayX = 1.0 (topRight) -> 50.
    // flippedX = 220 - 50 = 170. Still overflows right edge
    // (170+50 = 220 > 200).
    // FlipFit falls back to shift for X: x clamps to 200-50 = 150.
    final app = GenericOverlayApp(
      overlayChild: const SizedBox(width: 50, height: 50),
      padding: const EdgeInsets.fromLTRB(180, 170, 0, 0),
      anchorSize: const ui.Size(40, 30),
      viewportSize: const ui.Size(200, 200),
      position: const AnchoredPosition(
        anchorAlignment: Alignment.bottomLeft,
        overlayAlignment: Alignment.topLeft,
        collisionBehavior: CollisionBehavior.flipFit,
      ),
      onSetShowExposed: (setter) => setShow = setter,
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    setShow!(true);
    view.renderer.reconcile();

    expect(view.layout!.children!.length, 2);
    final overlayLayout = view.layout!.children![1];
    expect(overlayLayout.offset.dx, 150);
    expect(overlayLayout.offset.dy, 120);
  });

  testWidgets('Overlay System - Sibling Logical Anchor Position', (
    tester,
  ) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(400, 400),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    void Function(bool)? setShow;

    final app = Padding(
      padding: const EdgeInsets.fromLTRB(50, 60, 0, 0),
      child: CycleBoxLikeAnchor(
        overlayChild: const SizedBox(width: 60, height: 40),
        position: const AnchoredPosition(
          anchorAlignment: Alignment.bottomCenter,
          overlayAlignment: Alignment.topCenter,
          offset: ui.Offset(0, 6),
        ),
        onSetShowExposed: (setter) => setShow = setter,
      ),
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    setShow!(true);
    view.renderer.reconcile();

    expect(view.layout!.children!.length, 2);
    final overlayLayout = view.layout!.children![1];

    // Anchor: 40x30, global offset: (50, 60)
    // anchorPoint = (50, 60) + bottomCenter(20, 30) = (70, 90)
    // overlayPoint = topCenter(30, 0) of 60x40 = (30, 0)
    // offset = (0, 6)
    // target = (70, 90) - (30, 0) + (0, 6) = (40, 96)
    expect(overlayLayout.offset, const ui.Offset(40, 96));
    expect(overlayLayout.size, const ui.Size(60, 40));
  });

  testWidgets('Overlay System - Multi-View Scoping', (tester) async {
    final view1 = TestView(
      viewId: 1,
      physicalSize: const ui.Size(200, 200),
      devicePixelRatio: 1.0,
    );
    final host1 = MockHost(view1);

    final view2 = TestView(
      viewId: 2,
      physicalSize: const ui.Size(300, 300),
      devicePixelRatio: 1.0,
    );
    final host2 = MockHost(view2);

    void Function(bool)? setShow1;
    void Function(bool)? setShow2;

    final app1 = TestApp(
      overlayChild: const SizedBox(
        key: .local('overlay1'),
        width: 50,
        height: 50,
      ),
      onSetShowExposed: (setter) => setShow1 = setter,
    );

    final app2 = TestApp(
      overlayChild: const SizedBox(
        key: .local('overlay2'),
        width: 60,
        height: 60,
      ),
      onSetShowExposed: (setter) => setShow2 = setter,
    );

    view1.mount(app1, host: host1);
    view1.renderer.reconcile();

    view2.mount(app2, host: host2);
    view2.renderer.reconcile();

    // Verify initial states
    expect(view1.layout!.children!.length, 1);
    expect(view2.layout!.children!.length, 1);

    // Show overlay in view 1
    setShow1!(true);
    view1.renderer.reconcile();

    // Verify view 1 has overlay, view 2 does not
    expect(view1.layout!.children!.length, 2);
    expect(view1.layout!.children![1].size, const ui.Size(50, 50));
    expect(view2.layout!.children!.length, 1);

    // Show overlay in view 2
    setShow2!(true);
    view2.renderer.reconcile();

    // Verify view 2 has overlay, view 1 remains isolated
    expect(view2.layout!.children!.length, 2);
    expect(view2.layout!.children![1].size, const ui.Size(60, 60));
    expect(view1.layout!.children!.length, 2);
  });

  testWidgets('Overlay System - Click backdrop to dismiss', (tester) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(400, 400),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    late void Function(bool) setShow;
    final app = BackdropDismissTestApp(
      onSetShowExposed: (setter) => setShow = setter,
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    // Initially no overlays shown
    expect(view.layout!.children!.length, 1);

    // Show overlays
    setShow(true);
    view.renderer.reconcile();

    // OverlaySystem layout has children:
    // [appLayout, backdropLayout, dropdownLayout]
    expect(view.layout!.children!.length, 3);
    final backdropLayout = view.layout!.children![1];
    final dropdownLayout = view.layout!.children![2];

    expect(backdropLayout.size, const ui.Size(400, 400));
    expect(dropdownLayout.size, const ui.Size(100, 100));

    // Simulate tap on backdrop (e.g. at (50, 50))
    const tapDown = ui.PointerData(
      device: 1,
      change: ui.PointerChange.down,
      physicalX: 50.0,
      physicalY: 50.0,
      timeStamp: Duration.zero,
    );
    const tapUp = ui.PointerData(
      device: 1,
      change: ui.PointerChange.up,
      physicalX: 50.0,
      physicalY: 50.0,
      timeStamp: Duration.zero,
    );

    view.pointerDispatcher!(tapDown);
    view.pointerDispatcher!(tapUp);
    view.renderer.reconcile();

    // The onTap callback of the backdrop should have closed the overlays
    expect(view.layout!.children!.length, 1);
  });

  testWidgets(
    'Overlay System - RelativeOffsetPosition with transformed anchor',
    (tester) async {
      final view = TestView(
        viewId: 0,
        physicalSize: const ui.Size(400, 400),
        devicePixelRatio: 1.0,
      );
      final host = MockHost(view);

      void Function(bool)? setShow;

      final app = TransformedAnchorApp(
        overlayChild: const SizedBox(width: 50, height: 30),
        position: const RelativeOffsetPosition(
          localOffset: ui.Offset(10, 15),
          overlayAlignment: Alignment.center,
          offset: ui.Offset(5, 5),
        ),
        onSetShowExposed: (setter) => setShow = setter,
      );

      view.mount(app, host: host);
      view.renderer.reconcile();

      setShow!(true);
      view.renderer.reconcile();

      expect(view.layout!.children!.length, 2);
      final overlayLayout = view.layout!.children![1];
      // Sibling is translated by (20, 30), size: 40x30.
      // So its global offset is (20, 30).
      // anchorPoint = (20, 30) + localOffset(10, 15) = (30, 45).
      // overlayPoint = center(25, 15) of 50x30.
      // target = (30, 45) - (25, 15) + offset(5, 5) = (10, 35).
      expect(overlayLayout.offset, const ui.Offset(10, 35));
    },
  );

  testWidgets('Overlay System - RelativeOffsetPosition with rotating anchor', (
    tester,
  ) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(400, 400),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    void Function(bool)? setShow;
    ui.Offset? hoverLocalPos;

    final app = RotatingAnchorApp(
      overlayChild: const SizedBox(width: 50, height: 30),
      onSetShowExposed: (setter) => setShow = setter,
      onHoverOffsetChanged: (offset) => hoverLocalPos = offset,
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    // Hover at physical coordinates (80, 50)
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.hover,
            physicalX: 80,
            physicalY: 50,
            device: 1,
            timeStamp: Duration.zero,
            kind: ui.PointerDeviceKind.mouse,
          ),
        ],
      ),
    );

    setShow!(true);
    view.renderer.reconcile();

    expect(hoverLocalPos, const ui.Offset(80, 50));
    expect(view.layout!.children!.length, 2);
    final overlayLayout = view.layout!.children![1];
    expect(overlayLayout.offset, const ui.Offset(92, 62));
  });
}

class BackdropDismissTestApp extends Component {
  final void Function(void Function(bool)) onSetShowExposed;

  const BackdropDismissTestApp({super.key, required this.onSetShowExposed});

  @override
  Iterable<Component>? render() {
    final (show, setShow) = useState(false);
    onSetShowExposed(setShow);

    return [
      const SizedBox(width: 400, height: 400),
      if (show) ...[
        Overlay(
          child: GestureDetector(
            onTap: () => setShow(false),
            child: const SizedBox.expand(),
          ),
        ),
        const Overlay(
          position: OverlayPosition.anchored(
            anchorAlignment: Alignment.center,
            overlayAlignment: Alignment.topLeft,
          ),
          child: SizedBox(width: 100, height: 100),
        ),
      ],
    ];
  }
}

class TransformedAnchorApp extends Component {
  final Component overlayChild;
  final OverlayPosition position;
  final void Function(void Function(bool)) onSetShowExposed;

  const TransformedAnchorApp({
    super.key,
    required this.overlayChild,
    required this.position,
    required this.onSetShowExposed,
  });

  @override
  get props => (overlayChild, position);

  @override
  Iterable<Component>? render() {
    final (show, setShow) = useState(false);
    onSetShowExposed(setShow);

    return [
      Transform.translate(
        offset: const ui.Offset(20, 30),
        child: InnerAnchor(
          overlayChild: overlayChild,
          position: position,
          show: show,
          size: const ui.Size(40, 30),
        ),
      ),
    ];
  }
}

class RotatingAnchorApp extends Component {
  final Component overlayChild;
  final void Function(void Function(bool)) onSetShowExposed;
  final void Function(ui.Offset) onHoverOffsetChanged;

  const RotatingAnchorApp({
    super.key,
    required this.overlayChild,
    required this.onSetShowExposed,
    required this.onHoverOffsetChanged,
  });

  @override
  get props => (overlayChild,);

  @override
  Iterable<Component>? render() {
    final (show, setShow) = useState(false);
    final (hoverOffset, setHoverOffset) = useState<ui.Offset?>(null);
    onSetShowExposed(setShow);

    return [
      GestureDetector(
        onPointerHover: (event) {
          setHoverOffset(event.localPosition);
          onHoverOffsetChanged(event.localPosition);
        },
        child: Transform.rotate(
          angle: math.pi / 2.0, // 90 degrees
          alignment: Alignment.center,
          child: const SizedBox(width: 100, height: 100),
        ),
      ),
      if (show && hoverOffset != null)
        Overlay(
          position: RelativeOffsetPosition(
            localOffset: hoverOffset,
            overlayAlignment: Alignment.topLeft,
            offset: const ui.Offset(12, 12),
          ),
          child: overlayChild,
        ),
    ];
  }
}
