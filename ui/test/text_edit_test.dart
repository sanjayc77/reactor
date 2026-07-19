import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_ui/reactor_ui.dart';

void main() {
  group('TextEdit Widget tests', () {
    late MockHost mockHost;
    late View view;

    setUp(() {
      mockHost = MockHost();
      view = mockHost.implicitView!;
    });

    testWidgets('Renders text correctly', (tester) async {
      final app = const TextEdit(initialText: 'Hello Reactor');
      view.mount(app, host: mockHost);
      view.renderer.reconcile();

      expect(view.layout, isNotNull);
      view.unmount();
    });

    testWidgets('Focus node handshake connects and disconnects keyboard', (
      tester,
    ) async {
      final node = FocusNode();
      FocusManager? focusManager;

      final app = MockComponent(
        onCapture: (fm) => focusManager = fm,
        child: TextEdit(initialText: 'Focus Test', focusNode: node),
      );

      view.mount(app, host: mockHost);
      view.renderer.reconcile();

      expect(focusManager, isNotNull);
      expect(focusManager!.focusedNode, isNull);

      // Claim focus
      focusManager!.requestFocus(node);
      view.renderer.reconcile();

      expect(focusManager!.focusedNode, same(node));

      // KeyData routing should work
      final keyData = const ui.KeyData(
        type: ui.KeyEventType.down,
        logical: 42,
        physical: 0,
        timeStamp: Duration.zero,
        character: '',
        synthesized: false,
      );

      view.dispatchKeyData(keyData);
      expect(focusManager!.focusedNode, same(node));

      // Clean up focus and unmount
      focusManager!.unfocus();
      view.renderer.reconcile();
      view.unmount();
    });

    testWidgets('Tapping at new index resets caret blink to visible', (
      tester,
    ) async {
      final node = FocusNode();
      FocusManager? focusManager;

      final app = MockComponent(
        onCapture: (fm) => focusManager = fm,
        child: TextEdit(initialText: 'Focus Test', focusNode: node),
      );

      view.mount(app, host: mockHost);
      view.renderer.reconcile();

      // Request focus
      focusManager!.requestFocus(node);
      view.renderer.reconcile();

      // Find the TextEditPainter in the layout tree
      TextEditPainter findPainter() {
        TextEditPainter? found;
        void walk(Layout layout) {
          if (layout.painter is TextEditPainter) {
            found = layout.painter as TextEditPainter;
          }
          if (layout.children != null) {
            for (final child in layout.children!) {
              walk(child);
            }
          }
        }

        walk(view.layout!);
        return found!;
      }

      // Initial state: active caret is visible
      expect(findPainter().showCaret, isTrue);

      // Advance time by 600ms so caret blinks out
      await tester.pump(const Duration(milliseconds: 600));
      view.renderer.reconcile();

      // Caret should now be invisible
      expect(findPainter().showCaret, isFalse);

      // Tap at a different character position (e.g. index 3)
      mockHost.onPointerDataPacket!(
        const ui.PointerDataPacket(
          data: [
            ui.PointerData(
              viewId: 0,
              change: ui.PointerChange.down,
              physicalX: 30.0,
              physicalY: 5.0,
              device: 1,
              timeStamp: Duration.zero,
              kind: ui.PointerDeviceKind.mouse,
            ),
          ],
        ),
      );

      view.renderer.reconcile();

      // Check if it immediately became visible
      expect(findPainter().showCaret, isTrue);

      view.unmount();
    });

    testWidgets('Tapping inside padding area focuses TextEdit', (tester) async {
      final node = FocusNode();
      FocusManager? focusManager;

      final app = MockComponent(
        onCapture: (fm) => focusManager = fm,
        child: TextEdit(
          initialText: 'Focus Test',
          focusNode: node,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
        ),
      );

      view.mount(app, host: mockHost);
      view.renderer.reconcile();

      expect(focusManager, isNotNull);
      expect(focusManager!.focusedNode, isNull);

      // Dispatch a tap down/up within the padding area (e.g. at x = 5.0, y = 5.0, which is inside padding left/top)
      mockHost.onPointerDataPacket!(
        const ui.PointerDataPacket(
          data: [
            ui.PointerData(
              viewId: 0,
              change: ui.PointerChange.down,
              physicalX: 5.0,
              physicalY: 5.0,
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
              physicalX: 5.0,
              physicalY: 5.0,
              device: 1,
              timeStamp: Duration.zero,
              kind: ui.PointerDeviceKind.mouse,
            ),
          ],
        ),
      );

      view.renderer.reconcile();

      // TextEdit should now be focused
      expect(focusManager!.focusedNode, same(node));

      view.unmount();
    });

    testWidgets(
      'Tapping between two TextEdits synchronizes carets in the same frame',
      (tester) async {
        final nodeA = FocusNode();
        final nodeB = FocusNode();
        FocusManager? focusManager;

        final app = MockComponent(
          onCapture: (fm) => focusManager = fm,
          child: Column(
            children: [
              TextEdit(
                initialText: 'Field A',
                focusNode: nodeA,
                key: const LocalKey('A'),
              ),
              TextEdit(
                initialText: 'Field B',
                focusNode: nodeB,
                key: const LocalKey('B'),
              ),
            ],
          ),
        );

        view.mount(app, host: mockHost);
        view.renderer.reconcile();

        // Helper to find both painters
        List<TextEditPainter> findPainters() {
          final found = <TextEditPainter>[];
          void walk(Layout layout) {
            if (layout.painter is TextEditPainter) {
              found.add(layout.painter as TextEditPainter);
            }
            if (layout.children != null) {
              for (final child in layout.children!) {
                walk(child);
              }
            }
          }

          walk(view.layout!);
          return found;
        }

        // Focus field A
        focusManager!.requestFocus(nodeA);
        view.renderer.reconcile();

        var painters = findPainters();
        expect(painters, hasLength(2));
        // First painter (A) should have showCaret = true,
        // second (B) should have showCaret = false
        expect(painters[0].showCaret, isTrue);
        expect(painters[1].showCaret, isFalse);

        // Now tap on field B. Since Field B starts at y = 35.0
        // (Field A height is 16 + padding vertical 20 = 36),
        // we tap at x = 10.0,

        // y = 45.0.
        mockHost.onPointerDataPacket!(
          const ui.PointerDataPacket(
            data: [
              ui.PointerData(
                viewId: 0,
                change: ui.PointerChange.down,
                physicalX: 10.0,
                physicalY: 45.0,
                device: 1,
                timeStamp: Duration.zero,
                kind: ui.PointerDeviceKind.mouse,
              ),
            ],
          ),
        );

        // Reconcile
        view.renderer.reconcile();

        painters = findPainters();
        expect(painters, hasLength(2));
        // First painter (A) should now have showCaret = false,
        // second (B) should have showCaret = true

        expect(painters[0].showCaret, isFalse);
        expect(painters[1].showCaret, isTrue);

        view.unmount();
      },
    );

    testWidgets('Tab key cycles focus between TextEdits', (tester) async {
      final nodeA = FocusNode();
      final nodeB = FocusNode();
      FocusManager? focusManager;

      final app = MockComponent(
        onCapture: (fm) => focusManager = fm,
        child: Column(
          children: [
            TextEdit(
              initialText: 'Field A',
              focusNode: nodeA,
              key: const LocalKey('A'),
            ),
            TextEdit(
              initialText: 'Field B',
              focusNode: nodeB,
              key: const LocalKey('B'),
            ),
          ],
        ),
      );

      view.mount(app, host: mockHost);
      view.renderer.reconcile();

      expect(focusManager, isNotNull);
      expect(focusManager!.focusedNode, isNull);

      // 1. Focus Field A
      focusManager!.requestFocus(nodeA);
      view.renderer.reconcile();
      expect(focusManager!.focusedNode, same(nodeA));

      // 2. Dispatch Tab key down -> should cycle to Field B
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
      expect(focusManager!.focusedNode, same(nodeB));

      // 3. Dispatch Tab key down again -> should cycle back to Field A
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
      expect(focusManager!.focusedNode, same(nodeA));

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
      expect(focusManager!.focusedNode, same(nodeB));

      view.unmount();
    });

    testWidgets('Autofocus focuses TextEdit upon startup', (tester) async {
      FocusManager? focusManager;

      final app = MockComponent(
        onCapture: (fm) => focusManager = fm,
        child: const TextEdit(initialText: 'Autofocus Test', autofocus: true),
      );

      view.mount(app, host: mockHost);
      view.renderer.reconcile();

      expect(focusManager, isNotNull);
      expect(focusManager!.focusedNode, isNotNull);

      // Find the painter and verify caretaker is active
      TextEditPainter findPainter() {
        TextEditPainter? found;
        void walk(Layout layout) {
          if (layout.painter is TextEditPainter) {
            found = layout.painter as TextEditPainter;
          }
          if (layout.children != null) {
            for (final child in layout.children!) {
              walk(child);
            }
          }
        }

        walk(view.layout!);
        return found!;
      }

      expect(findPainter().showCaret, isTrue);

      view.unmount();
    });
  });
}

class MockComponent extends Component {
  final void Function(FocusManager) onCapture;
  final Component child;
  const MockComponent({
    super.key,
    required this.onCapture,
    required this.child,
  });

  @override
  get props => (child,);

  @override
  Iterable<Component>? render() {
    final fm = useContext(focusManagerContext)!;
    onCapture(fm);
    return [child];
  }
}
