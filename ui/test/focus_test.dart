import 'dart:ui' as ui;
import 'package:test/test.dart';
import 'package:reactor_ui/reactor_ui.dart';

void main() {
  group('Focus Management tests', () {
    test('FocusNode initialization', () {
      final node1 = FocusNode();
      final node2 = FocusNode();
      expect(node1.id, isNot(equals(node2.id)));
      expect(node1.onKeyEvent, isNull);
    });

    test('FocusManager manages focus and notifies onChanged', () {
      final manager = FocusManager();
      final node = FocusNode();
      FocusNode? notifiedNode;
      int notifications = 0;

      manager.onChanged = (n) {
        notifiedNode = n;
        notifications++;
      };

      expect(manager.focusedNode, isNull);

      manager.requestFocus(node);
      expect(manager.focusedNode, same(node));
      expect(notifiedNode, same(node));
      expect(notifications, equals(1));

      // Re-requesting same node does not notify
      manager.requestFocus(node);
      expect(notifications, equals(1));

      manager.unfocus();
      expect(manager.focusedNode, isNull);
      expect(notifiedNode, isNull);
      expect(notifications, equals(2));
    });

    test('FocusSystem renders and routes key events', () {
      final mockHost = MockHost();
      final view = mockHost.implicitView!;
      final node = FocusNode();
      bool keyEventHandled = false;

      node.onKeyEvent = (keyData) {
        if (keyData.logical == 42) {
          keyEventHandled = true;
          return true;
        }
        return false;
      };

      FocusNode? activeFocusNode;
      FocusManager? focusManager;

      final app = MockComponent((manager, focused) {
        focusManager = manager;
        activeFocusNode = focused;
      });

      view.mount(app, host: mockHost);
      view.renderer.reconcile();

      expect(focusManager, isNotNull);
      expect(activeFocusNode, isNull);

      // Claim focus
      focusManager!.requestFocus(node);
      view.renderer.reconcile();
      expect(activeFocusNode, same(node));

      // Dispatch a key event
      final keyData = const ui.KeyData(
        type: ui.KeyEventType.down,
        logical: 42,
        physical: 0,
        timeStamp: Duration.zero,
        character: '',
        synthesized: false,
      );

      final handled = view.dispatchKeyData(keyData);
      expect(handled, isTrue);
      expect(keyEventHandled, isTrue);

      // Unfocus and dispatch another event
      keyEventHandled = false;
      focusManager!.unfocus();
      view.renderer.reconcile();
      expect(activeFocusNode, isNull);

      final handled2 = view.dispatchKeyData(keyData);
      expect(handled2, isFalse);
      expect(keyEventHandled, isFalse);
    });

    test('FocusSystem dismisses focus on tap outside', () {
      final mockHost = MockHost();
      final view = mockHost.implicitView!;
      final node = FocusNode();
      FocusManager? focusManager;
      FocusNode? activeFocusNode;

      final app = MockComponent((manager, focused) {
        focusManager = manager;
        activeFocusNode = focused;
      });

      view.mount(app, host: mockHost);
      view.renderer.reconcile();

      expect(focusManager, isNotNull);
      expect(activeFocusNode, isNull);

      // Claim focus
      focusManager!.requestFocus(node);
      view.renderer.reconcile();
      expect(activeFocusNode, same(node));

      // Dispatch a tap down/up on the empty background
      mockHost.onPointerDataPacket!(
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

      mockHost.onPointerDataPacket!(
        const ui.PointerDataPacket(
          data: [
            ui.PointerData(
              viewId: 0,
              change: ui.PointerChange.up,
              physicalX: 100,
              physicalY: 100,
              device: 1,
              timeStamp: Duration.zero,
              kind: ui.PointerDeviceKind.mouse,
            ),
          ],
        ),
      );

      // Reconcile to process state changes
      view.renderer.reconcile();

      // The focus node should have been unfocused
      expect(focusManager!.focusedNode, isNull);
      expect(activeFocusNode, isNull);
    });
  });
}

class MockComponent extends Component {
  final void Function(FocusManager, FocusNode?) callback;
  const MockComponent(this.callback);

  @override
  Iterable<Component>? render() {
    final manager = useContext(focusManagerContext)!;
    final focused = useContext(focusContext);
    callback(manager, focused);
    return const [SizedBox()];
  }
}
