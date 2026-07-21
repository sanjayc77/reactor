import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_ui/reactor_ui.dart';

void main() {
  testWidgets('Gesture Arena - Tap vs Pan (Pan Wins on move past slop)', (
    tester,
  ) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(200, 200),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    final List<String> logs = [];

    final app = GestureDetector(
      onTapDown: (e) => logs.add('tap_down'),
      onTapUp: (e) => logs.add('tap_up'),
      onTap: () => logs.add('tap'),
      onTapCancel: () => logs.add('tap_cancel'),
      onPanStart: (e) => logs.add('pan_start'),
      onPanUpdate: (delta) => logs.add('pan_update:${delta.dx},${delta.dy}'),
      onPanEnd: () => logs.add('pan_end'),
      onPanCancel: () => logs.add('pan_cancel'),
      child: const SizedBox(width: 100, height: 100),
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    // 1. Down event
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.down,
            physicalX: 50,
            physicalY: 50,
            device: 1,
            timeStamp: Duration.zero,
          ),
        ],
      ),
    );

    // Initially, TapDown fires because Tap is still a candidate.
    // Pan does not start yet.
    expect(logs, ['tap_down']);
    logs.clear();

    // 2. Move slightly (less than slop of 18.0, e.g. move by 5px)
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.move,
            physicalX: 55,
            physicalY: 50,
            device: 1,
            timeStamp: Duration(milliseconds: 10),
          ),
        ],
      ),
    );

    // No updates yet because it hasn't exceeded slop
    expect(logs, isEmpty);

    // 3. Move past slop (move by 25px total -> 50 to 75)
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.move,
            physicalX: 75,
            physicalY: 50,
            device: 1,
            timeStamp: Duration(milliseconds: 20),
          ),
        ],
      ),
    );

    // Pan should win, forcing Tap to cancel
    expect(logs, ['tap_cancel', 'pan_start', 'pan_update:25.0,0.0']);
    logs.clear();

    // 4. Move more (another 10px -> 75 to 85)
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.move,
            physicalX: 85,
            physicalY: 50,
            device: 1,
            timeStamp: Duration(milliseconds: 30),
          ),
        ],
      ),
    );

    expect(logs, ['pan_update:10.0,0.0']);
    logs.clear();

    // 5. Up event
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.up,
            physicalX: 85,
            physicalY: 50,
            device: 1,
            timeStamp: Duration(milliseconds: 40),
          ),
        ],
      ),
    );

    expect(logs, ['pan_end']);
  });

  testWidgets('Gesture Arena - Tap vs Pan (Tap Wins on release inside slop)', (
    tester,
  ) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(200, 200),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    final List<String> logs = [];

    final app = GestureDetector(
      onTapDown: (e) => logs.add('tap_down'),
      onTapUp: (e) => logs.add('tap_up'),
      onTap: () => logs.add('tap'),
      onTapCancel: () => logs.add('tap_cancel'),
      onPanStart: (e) => logs.add('pan_start'),
      onPanUpdate: (delta) => logs.add('pan_update'),
      onPanEnd: () => logs.add('pan_end'),
      onPanCancel: () => logs.add('pan_cancel'),
      child: const SizedBox(width: 100, height: 100),
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    // 1. Down event
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.down,
            physicalX: 50,
            physicalY: 50,
            device: 1,
            timeStamp: Duration.zero,
          ),
        ],
      ),
    );

    expect(logs, ['tap_down']);
    logs.clear();

    // 2. Move slightly (within slop, 5px)
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.move,
            physicalX: 55,
            physicalY: 50,
            device: 1,
            timeStamp: Duration(milliseconds: 10),
          ),
        ],
      ),
    );

    expect(logs, isEmpty);

    // 3. Up event (without exceeding slop)
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.up,
            physicalX: 55,
            physicalY: 50,
            device: 1,
            timeStamp: Duration(milliseconds: 20),
          ),
        ],
      ),
    );

    // Tap wins, Pan is rejected (and since it never started, no pan_cancel/pan_end is fired)
    expect(logs, ['tap_up', 'tap']);
  });

  testWidgets('Gesture Arena - Multi-touch isolation', (tester) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(200, 200),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    final List<String> logs = [];

    final app = GestureDetector(
      onTapDown: (e) => logs.add('tap_down:${e.pointer}'),
      onTapUp: (e) => logs.add('tap_up:${e.pointer}'),
      onTap: () => logs.add('tap'),
      onTapCancel: () => logs.add('tap_cancel'),
      onPanStart: (e) => logs.add('pan_start:${e.pointer}'),
      onPanEnd: () => logs.add('pan_end'),
      child: const SizedBox(width: 100, height: 100),
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    // 1. Pointer 1 Down
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.down,
            physicalX: 20,
            physicalY: 20,
            device: 1,
          ),
        ],
      ),
    );

    expect(logs, ['tap_down:1']);
    logs.clear();

    // 2. Pointer 2 Down
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.down,
            physicalX: 40,
            physicalY: 40,
            device: 2,
          ),
        ],
      ),
    );

    expect(logs, ['tap_down:2']);
    logs.clear();

    // 3. Pointer 1 moves past slop -> Pan starts for Pointer 1, cancels Tap 1
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.move,
            physicalX: 50, // moves from 20 to 50 (30px delta > 18)
            physicalY: 20,
            device: 1,
          ),
        ],
      ),
    );

    expect(logs, ['tap_cancel', 'pan_start:1']);
    logs.clear();

    // 4. Pointer 2 goes up -> Tap wins for Pointer 2
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.up,
            physicalX: 40,
            physicalY: 40,
            device: 2,
          ),
        ],
      ),
    );

    expect(logs, ['tap_up:2', 'tap']);
  });

  testWidgets('Gesture Arena - Mouse Pointer Kind uses 2.0px slop threshold', (
    tester,
  ) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(200, 200),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);
    final List<String> logs = [];

    final app = GestureDetector(
      onTapDown: (e) => logs.add('tap_down'),
      onPanStart: (e) => logs.add('pan_start'),
      onPanUpdate: (delta) => logs.add('pan_update:${delta.dx},${delta.dy}'),
      child: const SizedBox(width: 100, height: 100),
    );

    view.mount(app, host: host);
    view.renderer.reconcile();

    // 1. Mouse down event
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.down,
            physicalX: 50,
            physicalY: 50,
            kind: ui.PointerDeviceKind.mouse,
          ),
        ],
      ),
    );
    logs.clear();

    // 2. Move 1px (<= 2.0 slop for mouse) -> no pan start yet
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.move,
            physicalX: 51,
            physicalY: 50,
            kind: ui.PointerDeviceKind.mouse,
          ),
        ],
      ),
    );
    expect(logs, isEmpty);

    // 3. Move 3px total (> 2.0 slop for mouse) -> Pan wins!
    host.onPointerDataPacket!(
      const ui.PointerDataPacket(
        data: [
          ui.PointerData(
            viewId: 0,
            change: ui.PointerChange.move,
            physicalX: 53,
            physicalY: 50,
            kind: ui.PointerDeviceKind.mouse,
          ),
        ],
      ),
    );
    expect(logs, ['pan_start', 'pan_update:3.0,0.0']);
  });
}
