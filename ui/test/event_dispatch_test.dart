import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_ui/reactor_ui.dart';

// Top-level mock component classes for test cases:

class Button extends Component {
  final String name;
  final List<String> renderLogs;
  const Button(this.name, this.renderLogs);

  @override
  Iterable<Component>? render() {
    final isHovered = useHovered();
    final pressed = usePressed();
    print(
      'Button render: name=$name, '
      'listHashCode=${renderLogs.hashCode}, logs=$renderLogs',
    );
    renderLogs.add('$name: hover=$isHovered pressed=$pressed');
    return const SizedBox(width: 200, height: 100);
  }
}

class TapButton extends Component {
  final String name;
  final List<String> renderLogs;
  const TapButton(this.name, this.renderLogs);

  @override
  Iterable<Component>? render() {
    final tapped = useTapped();
    renderLogs.add('$name: tapped=$tapped');
    return GestureDetector(
      onTap: () {},
      child: const SizedBox(width: 200, height: 100),
    );
  }
}

class TestWrapper extends Component {
  final void Function(String) onTapLog;
  final void Function(void Function(int)) onStateSetterExposed;
  const TestWrapper({
    super.key,
    required this.onTapLog,
    required this.onStateSetterExposed,
  });

  @override
  Iterable<Component>? render() {
    final (value, setValue) = useState(0);
    onStateSetterExposed(setValue);
    return GestureDetector(
      onTap: () {
        onTapLog('tap: $value');
      },
      // Constant child to force bailout of the GestureDetector.
      child: const SizedBox(width: 200, height: 200),
    );
  }
}

void main() {
  test('Hit-Testing hierarchy with offsets and transforms', () {
    // Construct layout hierarchy:
    // Root (size: 200x200)
    //   └── Child (offset: 50, 50, size: 100x100)
    //         └── Grandchild (transform: diagonal3Values(0.5, 0.5, 1.0),
    //             size: 100x100) -> effectively 50x50 local size
    final grandchildLayout = Layout(
      size: const ui.Size(100, 100),
      transform: Matrix4.diagonal3Values(0.5, 0.5, 1.0),
    );

    final childLayout = Layout(
      size: const ui.Size(100, 100),
      offset: const ui.Offset(50, 50),
      children: [grandchildLayout],
    );

    final rootLayout = Layout(
      size: const ui.Size(200, 200),
      children: [childLayout],
    );

    // Test a point that hits nothing: (10, 10) should hit only root
    var path = <HitEntry>[];
    rootLayout.hitTest(const ui.Offset(10, 10), path);
    expect(path.length, 1);
    expect(path[0].layout, rootLayout);
    expect(path[0].localPosition, const ui.Offset(10, 10));

    // Test a point that hits child but not grandchild: (130, 130)
    path = [];
    // logical 130,130 -> local child: 80,80 -> grandchild: 160,160 (outside)
    rootLayout.hitTest(const ui.Offset(130, 130), path);
    expect(path.length, 2);
    expect(path[0].layout, childLayout);
    expect(path[1].layout, rootLayout);

    // Test a point that hits grandchild: (70, 70)
    // Local child: (70, 70) - (50, 50) = (20, 20)
    // Local grandchild: (20, 20) / 0.5 = (40, 40) (inside 100x100 bounds).
    path = [];
    rootLayout.hitTest(const ui.Offset(70, 70), path);
    expect(path.length, 3);
    expect(path[0].layout, grandchildLayout);
    expect(path[0].localPosition, const ui.Offset(40, 40));
    expect(path[1].layout, childLayout);
    expect(path[1].localPosition, const ui.Offset(20, 20));
    expect(path[2].layout, rootLayout);
    expect(path[2].localPosition, const ui.Offset(70, 70));
  });

  test('Hit-Testing with both non-zero offset and rotation transform', () {
    // Construct layout:
    // Child (offset: 50, 50, size: 100x100, transform: rotationZ(pi / 2))
    // Pi/2 (90 degrees clockwise) rotation around the child's local origin.
    // If we test a point at parent space (50, 60), which is local
    // offset (0, 10):
    // Translating by offset (50, 50) gives (0, 10).
    // Rotating counter-clockwise by 90 degrees around (0, 0) gives (10, 0).
    // So the point should map to (10, 0) in child's local space.
    final childLayout = Layout(
      size: const ui.Size(100, 100),
      offset: const ui.Offset(50, 50),
      transform: Matrix4.rotationZ(math.pi / 2.0),
    );

    final rootLayout = Layout(
      size: const ui.Size(200, 200),
      children: [childLayout],
    );

    final path = <HitEntry>[];
    final hit = rootLayout.hitTest(const ui.Offset(50, 60), path);
    expect(hit, true);
    expect(path.length, 2);
    expect(path[0].layout, childLayout);
    // (50, 60) - (50, 50) = (0, 10)
    // Rotate (0, 10) by -pi/2 gives (10, 0)
    expect(path[0].localPosition.dx, closeTo(10.0, 1e-5));
    expect(path[0].localPosition.dy, closeTo(0.0, 1e-5));
    expect(path[1].layout, rootLayout);
    expect(path[1].localPosition, const ui.Offset(50, 60));
  });

  testWidgets('PointerEvent Bubbling and stopPropagation', (tester) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(200, 200),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    final List<String> logs = [];

    final app = GestureDetector(
      onPointerDown: (e) => logs.add('root_down'),
      child: GestureDetector(
        onPointerDown: (e) {
          logs.add('child_down');
          e.stopPropagation();
        },
        child: GestureDetector(
          onPointerDown: (e) => logs.add('grandchild_down'),
          child: const SizedBox(width: 200, height: 200),
        ),
      ),
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    // Trigger pointer down event
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.down,
            physicalX: 100,
            physicalY: 100,
            device: 1,
            timeStamp: Duration.zero,
            kind: ui.PointerDeviceKind.mouse,
          ),
        ],
      ),
    );

    // Bubbling order: leaf to root, but should stop at child because of
    // stopPropagation()
    expect(logs, ['grandchild_down', 'child_down']);
  });

  testWidgets('Hover Enter and Exit transitions', (tester) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(200, 200),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    final List<String> logs = [];

    // Left half (0..100) is Detector A, right half (100..200) is Detector B
    final app = Row(
      children: [
        GestureDetector(
          onPointerEnter: (e) => logs.add('enter_A'),
          onPointerExit: (e) => logs.add('exit_A'),
          onPointerHover: (e) => logs.add('hover_A'),
          child: const SizedBox(width: 100, height: 200),
        ),
        GestureDetector(
          onPointerEnter: (e) => logs.add('enter_B'),
          onPointerExit: (e) => logs.add('exit_B'),
          onPointerHover: (e) => logs.add('hover_B'),
          child: const SizedBox(width: 100, height: 200),
        ),
      ],
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    // 1. Hover over Left side (50, 100)
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.hover,
            physicalX: 50,
            physicalY: 100,
            device: 1,
            timeStamp: Duration.zero,
            kind: ui.PointerDeviceKind.mouse,
          ),
        ],
      ),
    );

    expect(logs, ['enter_A', 'hover_A']);
    logs.clear();

    // 2. Hover move within Left side (60, 100)
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.hover,
            physicalX: 60,
            physicalY: 100,
            device: 1,
            timeStamp: Duration(milliseconds: 10),
            kind: ui.PointerDeviceKind.mouse,
          ),
        ],
      ),
    );

    expect(logs, ['hover_A']);
    logs.clear();

    // 3. Move to Right side (150, 100)
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.hover,
            physicalX: 150,
            physicalY: 100,
            device: 1,
            timeStamp: Duration(milliseconds: 20),
            kind: ui.PointerDeviceKind.mouse,
          ),
        ],
      ),
    );

    expect(logs, ['exit_A', 'enter_B', 'hover_B']);
  });

  testWidgets('Scroll events bubble', (tester) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(200, 200),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    final List<double> scrollLogs = [];

    final app = GestureDetector(
      onPointerScroll: (e) => scrollLogs.add(e.scrollDelta.dy),
      child: const SizedBox(width: 200, height: 200),
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    // Trigger scroll event
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.hover,
            signalKind: ui.PointerSignalKind.scroll,
            physicalX: 100,
            physicalY: 100,
            scrollDeltaY: 15.0,
            device: 1,
            timeStamp: Duration.zero,
            kind: ui.PointerDeviceKind.mouse,
          ),
        ],
      ),
    );

    expect(scrollLogs, [15.0]);
  });

  testWidgets('Tap success and cancel gestures', (tester) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(200, 200),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    final List<String> logs = [];

    final app = GestureDetector(
      onTapDown: (e) => logs.add('down'),
      onTapUp: (e) => logs.add('up'),
      onTap: () => logs.add('tap'),
      onTapCancel: () => logs.add('cancel'),
      child: const SizedBox(width: 100, height: 100),
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    // Scenario A: Successful Tap (down and up inside bounds)
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.down,
            physicalX: 50,
            physicalY: 50,
            device: 1,
          ),
        ],
      ),
    );

    expect(logs, ['down']);
    logs.clear();

    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.up,
            physicalX: 50,
            physicalY: 50,
            device: 1,
          ),
        ],
      ),
    );

    expect(logs, ['up', 'tap']);
    logs.clear();

    // Scenario B: Cancelled Tap (down inside bounds, move/up outside bounds)
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.down,
            physicalX: 50,
            physicalY: 50,
            device: 1,
          ),
        ],
      ),
    );

    expect(logs, ['down']);
    logs.clear();

    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.up,
            physicalX: 150, // Outside bounds (SizedBox is width 100)
            physicalY: 150,
            device: 1,
          ),
        ],
      ),
    );

    expect(logs, ['cancel']);
  });

  testWidgets('Reactive Interaction Hooks useHover and usePressed', (
    tester,
  ) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(200, 200),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    final List<String> renderLogs = [];

    view.mount(Button('btn', renderLogs), host: host);
    view.renderer.reconcile();

    print(formatFiberTree(view.renderer.reconciler.rootFiber));
    print(
      'Test: renderLogs hashCode=${renderLogs.hashCode}, '
      'logs=$renderLogs',
    );
    expect(renderLogs.last, 'btn: hover=false pressed=false');
    renderLogs.clear();

    // Hover on button
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.hover,
            physicalX: 50,
            physicalY: 50,
            device: 1,
          ),
        ],
      ),
    );
    view.renderer.reconcile();

    expect(renderLogs.last, 'btn: hover=true pressed=false');
    renderLogs.clear();

    // Press on button
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.down,
            physicalX: 50,
            physicalY: 50,
            device: 1,
          ),
        ],
      ),
    );
    view.renderer.reconcile();

    expect(renderLogs.last, 'btn: hover=true pressed=true');
    renderLogs.clear();

    // Release button
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.up,
            physicalX: 50,
            physicalY: 50,
            device: 1,
          ),
        ],
      ),
    );
    view.renderer.reconcile();

    expect(renderLogs.last, 'btn: hover=true pressed=false');
  });

  testWidgets('Stale Closure Prevention on Reconciler Bailout', (tester) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(200, 200),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    final List<String> tapLogs = [];
    void Function(int)? stateSetter;

    view.mount(
      TestWrapper(
        onTapLog: tapLogs.add,
        onStateSetterExposed: (setter) => stateSetter = setter,
      ),
      host: host,
    );
    view.renderer.reconcile();

    // Trigger tap (initially value = 0)
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.down,
            physicalX: 50,
            physicalY: 50,
            device: 1,
          ),
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.up,
            physicalX: 50,
            physicalY: 50,
            device: 1,
          ),
        ],
      ),
    );
    expect(tapLogs.last, 'tap: 0');
    tapLogs.clear();

    // Update state to 42 via the exposed state setter
    stateSetter!(42);
    view.renderer.reconcile();

    // Trigger tap again (value should be 42, showing it uses the fresh closure
    // even though GestureDetector bailed out)
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.down,
            physicalX: 50,
            physicalY: 50,
            device: 1,
          ),
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.up,
            physicalX: 50,
            physicalY: 50,
            device: 1,
          ),
        ],
      ),
    );
    expect(tapLogs.last, 'tap: 42');
  });

  testWidgets('IgnorePointer excludes child from hit path', (tester) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(200, 200),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    final List<String> logs = [];

    final app = Stack(
      children: [
        // Background child that is hitTestable
        GestureDetector(
          onPointerDown: (e) => logs.add('background_down'),
          child: const SizedBox(width: 200, height: 200),
        ),
        // Foreground child wrapped in IgnorePointer
        IgnorePointer(
          ignoring: true,
          child: GestureDetector(
            onPointerDown: (e) => logs.add('foreground_down'),
            child: const SizedBox(width: 200, height: 200),
          ),
        ),
      ],
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    // Trigger pointer down event at (100, 100)
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.down,
            physicalX: 100,
            physicalY: 100,
            device: 1,
            timeStamp: Duration.zero,
            kind: ui.PointerDeviceKind.mouse,
          ),
        ],
      ),
    );

    // Should only hit the background since foreground is ignored
    expect(logs, ['background_down']);
  });

  testWidgets('GestureDetector receives untransformed localPosition even when '
      'child is transformed', (tester) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(200, 200),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    ui.Offset? hoverLocalPos;

    final app = GestureDetector(
      onPointerHover: (e) {
        hoverLocalPos = e.localPosition;
      },
      child: Transform.rotate(
        angle: math.pi / 2.0, // 90 degrees clockwise
        child: const SizedBox(
          width: 100,
          height: 100,
          child: DecoratedBox(
            decoration: BoxDecoration(color: ui.Color(0xFFFF5555)),
          ),
        ),
      ),
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    // Trigger pointer hover event at (50, 60)
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.hover,
            physicalX: 50,
            physicalY: 60,
            device: 1,
            timeStamp: Duration.zero,
            kind: ui.PointerDeviceKind.mouse,
          ),
        ],
      ),
    );

    expect(hoverLocalPos, const ui.Offset(50, 60));
  });

  testWidgets('useTapped hook returns true transiently on tap release', (
    tester,
  ) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(200, 200),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    final List<String> renderLogs = [];

    view.mount(TapButton('btn', renderLogs), host: host);
    view.renderer.reconcile();

    expect(renderLogs.last, 'btn: tapped=false');
    renderLogs.clear();

    // 1. Pointer Down
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.down,
            physicalX: 50,
            physicalY: 50,
            device: 1,
          ),
        ],
      ),
    );
    view.renderer.reconcile();

    // Down state shouldn't trigger useTapped = true, and TapButton shouldn't
    // rebuild
    expect(renderLogs, isEmpty);

    // 2. Pointer Up (triggers onTap which schedules setGlobalTappedFibers)
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.up,
            physicalX: 50,
            physicalY: 50,
            device: 1,
          ),
        ],
      ),
    );
    view.renderer.reconcile();

    // On tap resolution, it should rebuild and show useTapped = true
    expect(renderLogs.last, 'btn: tapped=true');
    renderLogs.clear();

    // 3. Pump a frame to simulate useFrame clearing it
    host.pumpFrame(const Duration(milliseconds: 16));
    view.renderer.reconcile();

    // Next frame, it should have cleared
    expect(renderLogs.last, 'btn: tapped=false');
  });

  test('GestureDetector onDoubleTap and onTripleTap multi-tap detection', () {
    final host = MockHost();
    final view = host.implicitView!;

    int singleTapCount = 0;
    int doubleTapCount = 0;
    int tripleTapCount = 0;
    ui.Offset? lastDoubleTapPosition;

    final app = GestureDetector(
      onTap: () => singleTapCount++,
      onDoubleTap: (event) {
        doubleTapCount++;
        lastDoubleTapPosition = event.position;
      },
      onTripleTap: (event) {
        tripleTapCount++;
      },
      child: const SizedBox(width: 200, height: 200),
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    void dispatchClickAt(double x, double y, Duration timestamp) {
      host.onPointerDataPacket!(
        ui.PointerDataPacket(
          data: [
            ui.PointerData(
              viewId: 0,
              change: ui.PointerChange.down,
              physicalX: x,
              physicalY: y,
              device: 1,
              timeStamp: timestamp,
            ),
          ],
        ),
      );
      host.onPointerDataPacket!(
        ui.PointerDataPacket(
          data: [
            ui.PointerData(
              viewId: 0,
              change: ui.PointerChange.up,
              physicalX: x,
              physicalY: y,
              device: 1,
              timeStamp: timestamp + const Duration(milliseconds: 20),
            ),
          ],
        ),
      );
      view.renderer.reconcile();
    }

    // 1st click
    dispatchClickAt(50.0, 50.0, const Duration(milliseconds: 100));
    expect(singleTapCount, equals(1));
    expect(doubleTapCount, equals(0));
    expect(tripleTapCount, equals(0));

    // 2nd click within 200ms -> should trigger double tap
    dispatchClickAt(52.0, 50.0, const Duration(milliseconds: 300));
    expect(singleTapCount, equals(2));
    expect(doubleTapCount, equals(1));
    expect(tripleTapCount, equals(0));
    expect(lastDoubleTapPosition, equals(const ui.Offset(52.0, 50.0)));

    // 3rd click within 200ms -> should trigger triple tap
    dispatchClickAt(53.0, 50.0, const Duration(milliseconds: 500));
    expect(singleTapCount, equals(3));
    expect(doubleTapCount, equals(1));
    expect(tripleTapCount, equals(1));

    view.unmount();
  });
}
