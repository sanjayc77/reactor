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

    test('FocusSystem Tab cycling and Escape dismissal', () {
      final mockHost = MockHost();
      final view = mockHost.implicitView!;
      final node1 = FocusNode();
      final node2 = FocusNode();
      final node3 = FocusNode(skipTraversal: true);

      FocusManager? focusManager;
      FocusNode? activeFocusNode;

      final app = FocusSystem(
        child: MockFocusTreeComponent(
          onCapture: (fm, fn) {
            focusManager = fm;
            activeFocusNode = fn;
          },
          nodes: [node1, node2, node3],
        ),
      );

      view.mount(app, host: mockHost);
      view.renderer.reconcile();

      expect(focusManager, isNotNull);
      expect(activeFocusNode, isNull);

      // Verify initial registration and order in formatFocusChain
      final focusChainStr = focusManager!.formatFocusChain();
      expect(
        focusChainStr,
        contains('FocusNode(id: ${node1.id}) on MockFocusNodeComponent'),
      );
      expect(
        focusChainStr,
        contains('FocusNode(id: ${node2.id}) on MockFocusNodeComponent'),
      );
      expect(
        focusChainStr,
        contains(
          'FocusNode(id: ${node3.id}) on MockFocusNodeComponent '
          '(skipTraversal)',
        ),
      );

      // 1. Tab when nothing is focused -> Should focus first node (node1)
      var handled = view.dispatchKeyData(
        const ui.KeyData(
          type: ui.KeyEventType.down,
          logical: 0x100000009, // Tab
          physical: 0,
          timeStamp: Duration.zero,
          character: '',
          synthesized: false,
        ),
      );
      expect(handled, isTrue);
      view.renderer.reconcile();
      expect(activeFocusNode, same(node1));

      // 2. Tab again -> Should focus node2
      handled = view.dispatchKeyData(
        const ui.KeyData(
          type: ui.KeyEventType.down,
          logical: 0x100000009, // Tab
          physical: 0,
          timeStamp: Duration.zero,
          character: '',
          synthesized: false,
        ),
      );
      expect(handled, isTrue);
      view.renderer.reconcile();
      expect(activeFocusNode, same(node2));

      // 3. Tab again -> node3 has skipTraversal, so wrap to node1
      handled = view.dispatchKeyData(
        const ui.KeyData(
          type: ui.KeyEventType.down,
          logical: 0x100000009, // Tab
          physical: 0,
          timeStamp: Duration.zero,
          character: '',
          synthesized: false,
        ),
      );
      expect(handled, isTrue);
      view.renderer.reconcile();
      expect(activeFocusNode, same(node1));

      // 4. Test Shift-Tab (Backward cycling)
      // Press Shift Left key down
      view.dispatchKeyData(
        const ui.KeyData(
          type: ui.KeyEventType.down,
          logical: 0x200000102, // Shift Left
          physical: 0,
          timeStamp: Duration.zero,
          character: '',
          synthesized: false,
        ),
      );

      // Press Tab key down
      handled = view.dispatchKeyData(
        const ui.KeyData(
          type: ui.KeyEventType.down,
          logical: 0x100000009, // Tab
          physical: 0,
          timeStamp: Duration.zero,
          character: '',
          synthesized: false,
        ),
      );
      expect(handled, isTrue);

      // Release Shift Left key
      view.dispatchKeyData(
        const ui.KeyData(
          type: ui.KeyEventType.up,
          logical: 0x200000102, // Shift Left
          physical: 0,
          timeStamp: Duration.zero,
          character: '',
          synthesized: false,
        ),
      );

      view.renderer.reconcile();
      // Should cycle backward from node1 to node2 (since node3 is skipped)
      expect(activeFocusNode, same(node2));

      // 5. Test Escape key dismissal
      handled = view.dispatchKeyData(
        const ui.KeyData(
          type: ui.KeyEventType.down,
          logical: 0x10000001b, // Escape
          physical: 0,
          timeStamp: Duration.zero,
          character: '',
          synthesized: false,
        ),
      );
      expect(handled, isTrue);
      view.renderer.reconcile();
      expect(activeFocusNode, isNull);

      view.unmount();
    });

    test('FocusSystem autofocus', () {
      final mockHost = MockHost();
      final view = mockHost.implicitView!;
      final node1 = FocusNode();
      final node2 = FocusNode(autofocus: true);
      final node3 = FocusNode();

      FocusManager? focusManager;
      FocusNode? activeFocusNode;

      final app = FocusSystem(
        child: MockFocusTreeComponent(
          onCapture: (fm, fn) {
            focusManager = fm;
            activeFocusNode = fn;
          },
          nodes: [node1, node2, node3],
        ),
      );

      view.mount(app, host: mockHost);
      view.renderer.reconcile();

      expect(focusManager, isNotNull);
      expect(activeFocusNode, same(node2));
      expect(focusManager!.focusedNode, same(node2));

      view.unmount();
    });

    test('FocusSystem multiple autofocus (Last-Wins)', () {
      final mockHost = MockHost();
      final view = mockHost.implicitView!;
      final node1 = FocusNode(autofocus: true);
      final node2 = FocusNode(autofocus: true);
      final node3 = FocusNode();

      FocusManager? focusManager;
      FocusNode? activeFocusNode;

      final app = FocusSystem(
        child: MockFocusTreeComponent(
          onCapture: (fm, fn) {
            focusManager = fm;
            activeFocusNode = fn;
          },
          nodes: [node1, node2, node3],
        ),
      );

      view.mount(app, host: mockHost);
      view.renderer.reconcile();

      expect(focusManager, isNotNull);
      expect(activeFocusNode, same(node2));
      expect(focusManager!.focusedNode, same(node2));

      view.unmount();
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

class MockFocusTreeComponent extends Component {
  final void Function(FocusManager, FocusNode?) onCapture;
  final List<FocusNode> nodes;
  const MockFocusTreeComponent({required this.onCapture, required this.nodes});

  @override
  get props => (nodes,);

  @override
  Iterable<Component>? render() {
    final fm = useContext(focusManagerContext)!;
    final focused = useContext(focusContext);
    onCapture(fm, focused);

    return nodes.map((node) => MockFocusNodeComponent(node: node)).toList();
  }
}

class MockFocusNodeComponent extends Component {
  final FocusNode node;
  const MockFocusNodeComponent({required this.node});

  @override
  get props => (node,);

  @override
  Iterable<Component>? render() {
    useFocus(node);
    return const [SizedBox()];
  }
}
