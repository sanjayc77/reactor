import 'dart:ui' as ui;
import 'package:flutter/services.dart';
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

    testWidgets(
      'Mouse drag selection selects exact range without offset drift',
      (tester) async {
        EditorStateSnapshot? currentState;
        final app = TextEdit(
          initialText: 'Hello from Reactor!',
          onChanged: (s) => currentState = s,
        );

        view.mount(app, host: mockHost);
        view.renderer.reconcile();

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

        final painter = findPainter();
        final endBoxes = painter.paragraph.getBoxesForRange(
          18,
          19,
          boxHeightStyle: ui.BoxHeightStyle.tight,
          boxWidthStyle: ui.BoxWidthStyle.tight,
        );
        final startBoxes = painter.paragraph.getBoxesForRange(
          11,
          12,
          boxHeightStyle: ui.BoxHeightStyle.tight,
          boxWidthStyle: ui.BoxWidthStyle.tight,
        );

        final endX = endBoxes.first.right + 12; // plus padding.left (12)
        final startX = startBoxes.first.left + 12;

        // Mouse down near end of string 'Hello from Reactor!'
        mockHost.onPointerDataPacket!(
          ui.PointerDataPacket(
            data: [
              ui.PointerData(
                viewId: 0,
                change: ui.PointerChange.down,
                physicalX: endX,
                physicalY: 15,
                device: 1,
                timeStamp: Duration.zero,
              ),
            ],
          ),
        );
        view.renderer.reconcile();

        // Drag left to middle of 'Reactor!'
        final midX = (endX + startX) / 2;
        mockHost.onPointerDataPacket!(
          ui.PointerDataPacket(
            data: [
              ui.PointerData(
                viewId: 0,
                change: ui.PointerChange.move,
                physicalX: midX,
                physicalY: 15,
                device: 1,
                timeStamp: const Duration(milliseconds: 10),
              ),
            ],
          ),
        );
        view.renderer.reconcile();

        // Drag left to start of 'Reactor!'
        mockHost.onPointerDataPacket!(
          ui.PointerDataPacket(
            data: [
              ui.PointerData(
                viewId: 0,
                change: ui.PointerChange.move,
                physicalX: startX,
                physicalY: 15,
                device: 1,
                timeStamp: const Duration(milliseconds: 20),
              ),
            ],
          ),
        );
        view.renderer.reconcile();

        expect(currentState, isNotNull);
        expect(currentState!.selectionStart, 11);
        expect(currentState!.selectionEnd, 19);

        view.unmount();
      },
    );

    testWidgets(
      'Mouse drag selection starting from middle of string does not inherit '
      'stale end selection',
      (tester) async {
        EditorStateSnapshot? currentState;
        final app = TextEdit(
          initialText: 'Hello from Reactor!',
          onChanged: (s) => currentState = s,
        );

        view.mount(app, host: mockHost);
        view.renderer.reconcile();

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

        final painter = findPainter();

        // Offset 9 is 'm' in 'from', offset 6 is 'f' in 'from'
        final mBoxes = painter.paragraph.getBoxesForRange(
          9,
          10,
          boxHeightStyle: ui.BoxHeightStyle.tight,
          boxWidthStyle: ui.BoxWidthStyle.tight,
        );
        final fBoxes = painter.paragraph.getBoxesForRange(
          6,
          7,
          boxHeightStyle: ui.BoxHeightStyle.tight,
          boxWidthStyle: ui.BoxWidthStyle.tight,
        );

        final mX = mBoxes.first.left + 12; // plus padding
        final fX = fBoxes.first.left + 12;

        // 1. Mouse down at 'm' (offset 9)
        mockHost.onPointerDataPacket!(
          ui.PointerDataPacket(
            data: [
              ui.PointerData(
                viewId: 0,
                change: ui.PointerChange.down,
                physicalX: mX,
                physicalY: 15,
                device: 1,
                timeStamp: Duration.zero,
              ),
            ],
          ),
        );

        // 2. Drag left to 'f' (offset 6)
        mockHost.onPointerDataPacket!(
          ui.PointerDataPacket(
            data: [
              ui.PointerData(
                viewId: 0,
                change: ui.PointerChange.move,
                physicalX: fX,
                physicalY: 15,
                device: 1,
                timeStamp: const Duration(milliseconds: 20),
              ),
            ],
          ),
        );
        view.renderer.reconcile();

        expect(currentState, isNotNull);
        expect(currentState!.selectionStart, 6);
        expect(currentState!.selectionEnd, 9);

        view.unmount();
      },
    );

    testWidgets(
      'Mouse drag selection across single narrow character updates selection '
      'instantly',
      (tester) async {
        EditorStateSnapshot? currentState;
        final app = TextEdit(
          initialText: 'Hi there',
          onChanged: (s) => currentState = s,
        );

        view.mount(app, host: mockHost);
        view.renderer.reconcile();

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

        final painter = findPainter();

        // Offset 1 is 'i' in 'Hi'
        final iBoxes = painter.paragraph.getBoxesForRange(
          1,
          2,
          boxHeightStyle: ui.BoxHeightStyle.tight,
          boxWidthStyle: ui.BoxWidthStyle.tight,
        );

        final iLeft = iBoxes.first.left + 12; // plus padding
        final iRight = iBoxes.first.right + 12;

        // 1. Mouse down at start of 'i' (offset 1)
        mockHost.onPointerDataPacket!(
          ui.PointerDataPacket(
            data: [
              ui.PointerData(
                viewId: 0,
                change: ui.PointerChange.down,
                physicalX: iLeft,
                physicalY: 15,
                kind: ui.PointerDeviceKind.mouse,
                device: 1,
                timeStamp: Duration.zero,
              ),
            ],
          ),
        );

        // 2. Small drag move to right end of 'i'
        mockHost.onPointerDataPacket!(
          ui.PointerDataPacket(
            data: [
              ui.PointerData(
                viewId: 0,
                change: ui.PointerChange.move,
                physicalX: iRight,
                physicalY: 15,
                kind: ui.PointerDeviceKind.mouse,
                device: 1,
                timeStamp: const Duration(milliseconds: 20),
              ),
            ],
          ),
        );
        view.renderer.reconcile();

        expect(currentState, isNotNull);
        expect(currentState!.selectionStart, 1);
        expect(currentState!.selectionEnd, 2);

        view.unmount();
      },
    );

    testWidgets(
      'Selection highlight hides on focus loss while selection state remains '
      'intact',
      (tester) async {
        FocusManager? focusManager;
        final nodeA = FocusNode();
        final nodeB = FocusNode();

        final app = MockComponent(
          onCapture: (fm) => focusManager = fm,
          child: Column(
            children: [
              TextEdit(
                initialText: 'Focus Test',
                focusNode: nodeA,
                value: const EditorStateSnapshot(
                  text: 'Focus Test',
                  selectionBase: 0,
                  selectionExtent: 5,
                ),
              ),
              TextEdit(initialText: 'Second Input', focusNode: nodeB),
            ],
          ),
        );

        view.mount(app, host: mockHost);
        view.renderer.reconcile();

        TextEditPainter findPainter() {
          TextEditPainter? found;
          void walk(Layout layout) {
            if (layout.painter is TextEditPainter) {
              final p = layout.painter as TextEditPainter;
              if (p.state.text == 'Focus Test') {
                found = p;
              }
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

        // 1. Focus nodeA
        focusManager!.requestFocus(nodeA);
        view.renderer.reconcile();

        var painter = findPainter();
        expect(painter.isFocused, isTrue);
        expect(painter.state.selectionStart, 0);
        expect(painter.state.selectionEnd, 5);

        // 2. Focus nodeB (unfocus nodeA)
        focusManager!.requestFocus(nodeB);
        view.renderer.reconcile();

        painter = findPainter();
        expect(painter.isFocused, isFalse);
        expect(painter.state.selectionStart, 0);
        expect(painter.state.selectionEnd, 5);

        view.unmount();
      },
    );

    testWidgets('Arrow Left collapses non-collapsed selection to start', (
      tester,
    ) async {
      EditorStateSnapshot? currentState;
      final node = FocusNode();
      FocusManager? focusManager;

      final app = MockComponent(
        onCapture: (fm) => focusManager = fm,
        child: TextEdit(
          initialText: 'Hello World',
          focusNode: node,
          value: const EditorStateSnapshot(
            text: 'Hello World',
            selectionBase: 2,
            selectionExtent: 7,
          ),
          onChanged: (s) => currentState = s,
        ),
      );

      view.mount(app, host: mockHost);
      view.renderer.reconcile();
      focusManager!.requestFocus(node);
      view.renderer.reconcile();

      // Dispatch Arrow Left
      final handled = view.dispatchKeyData(
        ui.KeyData(
          type: ui.KeyEventType.down,
          logical: LogicalKeyboardKey.arrowLeft.keyId,
          physical: 0,
          timeStamp: Duration.zero,
          character: '',
          synthesized: false,
        ),
      );
      expect(handled, isTrue);
      view.renderer.reconcile();

      expect(currentState, isNotNull);
      expect(currentState!.selectionBase, equals(2));
      expect(currentState!.selectionExtent, equals(2));
      expect(currentState!.isCollapsed, isTrue);

      view.unmount();
    });

    testWidgets('Arrow Right collapses non-collapsed selection to end', (
      tester,
    ) async {
      EditorStateSnapshot? currentState;
      final node = FocusNode();
      FocusManager? focusManager;

      final app = MockComponent(
        onCapture: (fm) => focusManager = fm,
        child: TextEdit(
          initialText: 'Hello World',
          focusNode: node,
          value: const EditorStateSnapshot(
            text: 'Hello World',
            selectionBase: 2,
            selectionExtent: 7,
          ),
          onChanged: (s) => currentState = s,
        ),
      );

      view.mount(app, host: mockHost);
      view.renderer.reconcile();
      focusManager!.requestFocus(node);
      view.renderer.reconcile();

      // Dispatch Arrow Right
      final handled = view.dispatchKeyData(
        ui.KeyData(
          type: ui.KeyEventType.down,
          logical: LogicalKeyboardKey.arrowRight.keyId,
          physical: 0,
          timeStamp: Duration.zero,
          character: '',
          synthesized: false,
        ),
      );
      expect(handled, isTrue);
      view.renderer.reconcile();

      expect(currentState, isNotNull);
      expect(currentState!.selectionBase, equals(7));
      expect(currentState!.selectionExtent, equals(7));
      expect(currentState!.isCollapsed, isTrue);

      view.unmount();
    });

    testWidgets(
      'Shift + Arrow Right extends selectionExtent preserving selectionBase',
      (tester) async {
        EditorStateSnapshot? currentState;
        final node = FocusNode();
        FocusManager? focusManager;

        final app = MockComponent(
          onCapture: (fm) => focusManager = fm,
          child: TextEdit(
            initialText: 'Hello World',
            focusNode: node,
            value: const EditorStateSnapshot(
              text: 'Hello World',
              selectionBase: 2,
              selectionExtent: 2,
            ),
            onChanged: (s) => currentState = s,
          ),
        );

        view.mount(app, host: mockHost);
        view.renderer.reconcile();
        focusManager!.requestFocus(node);
        view.renderer.reconcile();

        // Dispatch Shift Left key down
        view.dispatchKeyData(
          ui.KeyData(
            type: ui.KeyEventType.down,
            logical: LogicalKeyboardKey.shiftLeft.keyId,
            physical: 0,
            timeStamp: Duration.zero,
            character: '',
            synthesized: false,
          ),
        );

        // Dispatch Arrow Right key down
        final handled = view.dispatchKeyData(
          ui.KeyData(
            type: ui.KeyEventType.down,
            logical: LogicalKeyboardKey.arrowRight.keyId,
            physical: 0,
            timeStamp: Duration.zero,
            character: '',
            synthesized: false,
          ),
        );
        expect(handled, isTrue);
        view.renderer.reconcile();

        expect(currentState, isNotNull);
        expect(currentState!.selectionBase, equals(2));
        expect(currentState!.selectionExtent, equals(3));
        expect(currentState!.isCollapsed, isFalse);

        view.unmount();
      },
    );

    testWidgets('Cmd+A / Ctrl+A selects all text in field', (tester) async {
      EditorStateSnapshot? currentState;
      final node = FocusNode();
      FocusManager? focusManager;

      final app = MockComponent(
        onCapture: (fm) => focusManager = fm,
        child: TextEdit(
          initialText: 'Hello World',
          focusNode: node,
          value: const EditorStateSnapshot(
            text: 'Hello World',
            selectionBase: 2,
            selectionExtent: 2,
          ),
          onChanged: (s) => currentState = s,
        ),
      );

      view.mount(app, host: mockHost);
      view.renderer.reconcile();
      focusManager!.requestFocus(node);
      view.renderer.reconcile();

      // Dispatch Meta Left key down
      view.dispatchKeyData(
        ui.KeyData(
          type: ui.KeyEventType.down,
          logical: LogicalKeyboardKey.metaLeft.keyId,
          physical: 0,
          timeStamp: Duration.zero,
          character: '',
          synthesized: false,
        ),
      );

      // Dispatch 'a' key down
      final handled = view.dispatchKeyData(
        ui.KeyData(
          type: ui.KeyEventType.down,
          logical: LogicalKeyboardKey.keyA.keyId,
          physical: 0,
          timeStamp: Duration.zero,
          character: 'a',
          synthesized: false,
        ),
      );
      expect(handled, isTrue);
      view.renderer.reconcile();

      expect(currentState, isNotNull);
      expect(currentState!.selectionBase, equals(0));
      expect(currentState!.selectionExtent, equals(11));

      view.unmount();
    });

    testWidgets(
      'Arrow Up and Arrow Down in single line edit act as Home and End',
      (tester) async {
        EditorStateSnapshot? currentState;
        final node = FocusNode();
        FocusManager? focusManager;

        final app = MockComponent(
          onCapture: (fm) => focusManager = fm,
          child: TextEdit(
            initialText: 'Hello World',
            focusNode: node,
            value: const EditorStateSnapshot(
              text: 'Hello World',
              selectionBase: 5,
              selectionExtent: 5,
            ),
            onChanged: (s) => currentState = s,
          ),
        );

        view.mount(app, host: mockHost);
        view.renderer.reconcile();
        focusManager!.requestFocus(node);
        view.renderer.reconcile();

        // 1. Dispatch Arrow Up -> should act as Home (index 0)
        var handled = view.dispatchKeyData(
          ui.KeyData(
            type: ui.KeyEventType.down,
            logical: LogicalKeyboardKey.arrowUp.keyId,
            physical: 0,
            timeStamp: Duration.zero,
            character: '',
            synthesized: false,
          ),
        );
        expect(handled, isTrue);
        view.renderer.reconcile();

        expect(currentState, isNotNull);
        expect(currentState!.selectionBase, equals(0));
        expect(currentState!.selectionExtent, equals(0));

        // 2. Dispatch Arrow Down -> should act as End (index 11)
        handled = view.dispatchKeyData(
          ui.KeyData(
            type: ui.KeyEventType.down,
            logical: LogicalKeyboardKey.arrowDown.keyId,
            physical: 0,
            timeStamp: Duration.zero,
            character: '',
            synthesized: false,
          ),
        );
        expect(handled, isTrue);
        view.renderer.reconcile();

        expect(currentState!.selectionBase, equals(11));
        expect(currentState!.selectionExtent, equals(11));

        view.unmount();
      },
    );

    testWidgets(
      'Alt/Option or Ctrl + Arrow Right/Left navigates by word boundaries (first/last letter)',
      (tester) async {
        EditorStateSnapshot? currentState;
        final node = FocusNode();
        FocusManager? focusManager;

        final app = MockComponent(
          onCapture: (fm) => focusManager = fm,
          child: TextEdit(
            initialText: 'Hello World',
            focusNode: node,
            value: const EditorStateSnapshot(
              text: 'Hello World',
              selectionBase: 0,
              selectionExtent: 0,
            ),
            onChanged: (s) => currentState = s,
          ),
        );

        view.mount(app, host: mockHost);
        view.renderer.reconcile();
        focusManager!.requestFocus(node);
        view.renderer.reconcile();

        // Dispatch Alt Left key down
        view.dispatchKeyData(
          ui.KeyData(
            type: ui.KeyEventType.down,
            logical: LogicalKeyboardKey.altLeft.keyId,
            physical: 0,
            timeStamp: Duration.zero,
            character: '',
            synthesized: false,
          ),
        );

        // 1. Dispatch Arrow Right -> jump to end of "Hello" (index 5)
        var handled = view.dispatchKeyData(
          ui.KeyData(
            type: ui.KeyEventType.down,
            logical: LogicalKeyboardKey.arrowRight.keyId,
            physical: 0,
            timeStamp: Duration.zero,
            character: '',
            synthesized: false,
          ),
        );
        expect(handled, isTrue);
        view.renderer.reconcile();

        expect(currentState, isNotNull);
        expect(currentState!.selectionBase, equals(5));
        expect(currentState!.selectionExtent, equals(5));

        // 2. Dispatch Arrow Right -> jump to end of "World" (index 11)
        handled = view.dispatchKeyData(
          ui.KeyData(
            type: ui.KeyEventType.down,
            logical: LogicalKeyboardKey.arrowRight.keyId,
            physical: 0,
            timeStamp: Duration.zero,
            character: '',
            synthesized: false,
          ),
        );
        expect(handled, isTrue);
        view.renderer.reconcile();

        expect(currentState!.selectionBase, equals(11));
        expect(currentState!.selectionExtent, equals(11));

        // 3. Dispatch Arrow Left -> jump to start of "World" (index 6, 'W')
        handled = view.dispatchKeyData(
          ui.KeyData(
            type: ui.KeyEventType.down,
            logical: LogicalKeyboardKey.arrowLeft.keyId,
            physical: 0,
            timeStamp: Duration.zero,
            character: '',
            synthesized: false,
          ),
        );
        expect(handled, isTrue);
        view.renderer.reconcile();

        expect(currentState!.selectionBase, equals(6));
        expect(currentState!.selectionExtent, equals(6));

        // 4. Dispatch Arrow Left -> jump to start of "Hello" (index 0, 'H')
        handled = view.dispatchKeyData(
          ui.KeyData(
            type: ui.KeyEventType.down,
            logical: LogicalKeyboardKey.arrowLeft.keyId,
            physical: 0,
            timeStamp: Duration.zero,
            character: '',
            synthesized: false,
          ),
        );
        expect(handled, isTrue);
        view.renderer.reconcile();

        expect(currentState!.selectionBase, equals(0));
        expect(currentState!.selectionExtent, equals(0));

        view.unmount();
      },
    );

    testWidgets(
      'Double-click selects word and triple-click selects paragraph',
      (tester) async {
        EditorStateSnapshot? currentState;
        final node = FocusNode();
        FocusManager? focusManager;

        final app = MockComponent(
          onCapture: (fm) => focusManager = fm,
          child: TextEdit(
            initialText: 'Hello World',
            focusNode: node,
            value: const EditorStateSnapshot(
              text: 'Hello World',
              selectionBase: 0,
              selectionExtent: 0,
            ),
            onChanged: (s) => currentState = s,
          ),
        );

        view.mount(app, host: mockHost);
        view.renderer.reconcile();
        focusManager!.requestFocus(node);
        view.renderer.reconcile();

        void dispatchClickAt(double x, double y, Duration timestamp) {
          mockHost.onPointerDataPacket!(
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
          mockHost.onPointerDataPacket!(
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

        // 1. First click at x=10 (over "Hello") -> caret set
        dispatchClickAt(10.0, 10.0, const Duration(milliseconds: 100));

        // 2. Second click at x=10 -> double-click selects word "Hello"
        dispatchClickAt(10.0, 10.0, const Duration(milliseconds: 250));
        expect(currentState, isNotNull);
        expect(currentState!.selectionBase, equals(0));
        expect(currentState!.selectionExtent, equals(5));

        // 3. Third click at x=10 -> triple-click selects full text
        dispatchClickAt(10.0, 10.0, const Duration(milliseconds: 400));
        expect(currentState!.selectionBase, equals(0));
        expect(currentState!.selectionExtent, equals(11));

        view.unmount();
      },
    );

    testWidgets('Enter key inserts newline in multiline TextEdit', (
      tester,
    ) async {
      EditorStateSnapshot? currentState;
      final node = FocusNode();
      FocusManager? focusManager;

      final app = MockComponent(
        onCapture: (fm) => focusManager = fm,
        child: TextEdit(
          initialText: 'Line 1',
          focusNode: node,
          minLines: 3,
          maxLines: 3,
          value: const EditorStateSnapshot(
            text: 'Line 1',
            selectionBase: 6,
            selectionExtent: 6,
          ),
          onChanged: (s) => currentState = s,
        ),
      );

      view.mount(app, host: mockHost);
      view.renderer.reconcile();
      focusManager!.requestFocus(node);
      view.renderer.reconcile();

      // Dispatch Enter key down -> should insert \n
      final handled = view.dispatchKeyData(
        ui.KeyData(
          type: ui.KeyEventType.down,
          logical: LogicalKeyboardKey.enter.keyId,
          physical: 0,
          timeStamp: Duration.zero,
          character: '\n',
          synthesized: false,
        ),
      );
      expect(handled, isTrue);
      view.renderer.reconcile();

      expect(currentState, isNotNull);
      expect(currentState!.text, equals('Line 1\n'));
      expect(currentState!.selectionBase, equals(7));
      expect(currentState!.selectionExtent, equals(7));

      // Arrow Up in multiline navigates up to Line 1 (index 0..6)
      final handledUp = view.dispatchKeyData(
        ui.KeyData(
          type: ui.KeyEventType.down,
          logical: LogicalKeyboardKey.arrowUp.keyId,
          physical: 0,
          timeStamp: Duration.zero,
          character: '',
          synthesized: false,
        ),
      );
      expect(handledUp, isTrue);
      view.renderer.reconcile();

      expect(currentState!.selectionBase, lessThan(7));

      // Arrow Down in multiline navigates down to Line 2
      final handledDown = view.dispatchKeyData(
        ui.KeyData(
          type: ui.KeyEventType.down,
          logical: LogicalKeyboardKey.arrowDown.keyId,
          physical: 0,
          timeStamp: Duration.zero,
          character: '',
          synthesized: false,
        ),
      );
      expect(handledDown, isTrue);
      view.renderer.reconcile();

      expect(currentState!.selectionExtent, equals(7));

      view.unmount();
    });

    testWidgets(
      '3-line vertical navigation preserves X column and line targets',
      (tester) async {
        EditorStateSnapshot? currentState;
        final node = FocusNode();
        FocusManager? focusManager;

        final app = MockComponent(
          onCapture: (fm) => focusManager = fm,
          child: TextEdit(
            initialText: 'Line 1: Hello World\nLine 2: Foo\nLine 3: Bar',
            focusNode: node,
            minLines: 5,
            maxLines: 5,
            value: const EditorStateSnapshot(
              text: 'Line 1: Hello World\nLine 2: Foo\nLine 3: Bar',
              selectionBase: 23, // At 'F' in 'Line 2: Foo'
              selectionExtent: 23,
            ),
            onChanged: (s) => currentState = s,
          ),
        );

        view.mount(app, host: mockHost);
        view.renderer.reconcile();
        focusManager!.requestFocus(node);
        view.renderer.reconcile();

        // Press Arrow Up -> Should go to Line 1
        view.dispatchKeyData(
          ui.KeyData(
            type: ui.KeyEventType.down,
            logical: LogicalKeyboardKey.arrowUp.keyId,
            physical: 0,
            timeStamp: Duration.zero,
            character: '',
            synthesized: false,
          ),
        );
        view.renderer.reconcile();
        expect(currentState!.selectionBase, lessThan(20));

        // Press Arrow Down -> Should go back to Line 2
        view.dispatchKeyData(
          ui.KeyData(
            type: ui.KeyEventType.down,
            logical: LogicalKeyboardKey.arrowDown.keyId,
            physical: 0,
            timeStamp: Duration.zero,
            character: '',
            synthesized: false,
          ),
        );
        view.renderer.reconcile();
        expect(currentState!.selectionBase, greaterThanOrEqualTo(20));

        view.unmount();
      },
    );

    testWidgets(
      'stale closure prevention: vertical navigation after dynamic multiline'
      ' text update',
      (tester) async {
        EditorStateSnapshot? currentState;
        final node = FocusNode();
        FocusManager? focusManager;

        EditorStateSnapshot activeState = const EditorStateSnapshot(
          text: 'Initial Line',
          selectionBase: 12,
          selectionExtent: 12,
        );

        final app = MockComponent(
          onCapture: (fm) => focusManager = fm,
          child: TextEdit(
            initialText: 'Initial Line',
            focusNode: node,
            minLines: 5,
            maxLines: 5,
            value: activeState,
            onChanged: (s) {
              currentState = s;
              activeState = s;
            },
          ),
        );

        view.mount(app, host: mockHost);
        view.renderer.reconcile();
        focusManager!.requestFocus(node);
        view.renderer.reconcile();

        // Now dynamically update component to 3 lines (simulating multiline)
        activeState = const EditorStateSnapshot(
          text: 'Line 1: Hello\nLine 2: World\nLine 3: Test',
          selectionBase: 20, // Inside Line 2 ('World')
          selectionExtent: 20,
        );

        final updatedApp = MockComponent(
          onCapture: (fm) => focusManager = fm,
          child: TextEdit(
            initialText: 'Initial Line',
            focusNode: node,
            minLines: 5,
            maxLines: 5,
            value: activeState,
            onChanged: (s) {
              currentState = s;
              activeState = s;
            },
          ),
        );

        view.unmount();
        view.mount(updatedApp, host: mockHost);
        view.renderer.reconcile();
        focusManager!.requestFocus(node);
        view.renderer.reconcile();

        // Press Arrow Up -> Should go to Line 1
        view.dispatchKeyData(
          ui.KeyData(
            type: ui.KeyEventType.down,
            logical: LogicalKeyboardKey.arrowUp.keyId,
            physical: 0,
            timeStamp: Duration.zero,
            character: '',
            synthesized: false,
          ),
        );
        view.renderer.reconcile();

        expect(currentState, isNotNull);
        // Ensure caret moved to Line 1 (index < 14) and did NOT jump to 0/end!
        expect(currentState!.selectionBase, greaterThan(0));
        expect(currentState!.selectionBase, lessThan(14));

        view.unmount();
      },
    );

    testWidgets('multiline word navigation (Alt/Option + Arrow Left / Right)', (
      tester,
    ) async {
      EditorStateSnapshot? currentState;
      final node = FocusNode();
      FocusManager? focusManager;

      final app = MockComponent(
        onCapture: (fm) => focusManager = fm,
        child: TextEdit(
          initialText: 'Line 1: Alpha\nLine 2: Beta Gamma',
          focusNode: node,
          minLines: 5,
          maxLines: 5,
          value: const EditorStateSnapshot(
            text: 'Line 1: Alpha\nLine 2: Beta Gamma',
            selectionBase: 26, // At 'G' in 'Gamma' on Line 2
            selectionExtent: 26,
          ),
          onChanged: (s) => currentState = s,
        ),
      );

      view.mount(app, host: mockHost);
      view.renderer.reconcile();
      focusManager!.requestFocus(node);
      view.renderer.reconcile();

      // Dispatch Alt Left key down first
      view.dispatchKeyData(
        ui.KeyData(
          type: ui.KeyEventType.down,
          logical: LogicalKeyboardKey.altLeft.keyId,
          physical: 0,
          timeStamp: Duration.zero,
          character: '',
          synthesized: false,
        ),
      );

      // Alt + Arrow Left -> Should jump to start of 'Gamma' (22)
      view.dispatchKeyData(
        ui.KeyData(
          type: ui.KeyEventType.down,
          logical: LogicalKeyboardKey.arrowLeft.keyId,
          physical: 0,
          timeStamp: Duration.zero,
          character: '',
          synthesized: false,
        ),
      );
      view.renderer.reconcile();

      expect(currentState!.selectionExtent, equals(22));

      view.unmount();
    });

    testWidgets('multiline double click word selection', (tester) async {
      EditorStateSnapshot? currentState;
      final node = FocusNode();
      FocusManager? focusManager;

      final app = MockComponent(
        onCapture: (fm) => focusManager = fm,
        child: TextEdit(
          initialText: 'Line 1: Alpha\nLine 2: Beta Gamma',
          focusNode: node,
          minLines: 5,
          maxLines: 5,
          value: const EditorStateSnapshot(
            text: 'Line 1: Alpha\nLine 2: Beta Gamma',
            selectionBase: 0,
            selectionExtent: 0,
          ),
          onChanged: (s) => currentState = s,
        ),
      );

      view.mount(app, host: mockHost);
      view.renderer.reconcile();
      focusManager!.requestFocus(node);
      view.renderer.reconcile();

      // Double click on Line 2 ('Beta')
      view.dispatchPointerData(
        const ui.PointerData(
          change: ui.PointerChange.down,
          physicalX: 35.0,
          physicalY: 35.0,
        ),
      );
      view.dispatchPointerData(
        const ui.PointerData(
          change: ui.PointerChange.up,
          physicalX: 35.0,
          physicalY: 35.0,
        ),
      );
      view.dispatchPointerData(
        const ui.PointerData(
          change: ui.PointerChange.down,
          physicalX: 35.0,
          physicalY: 35.0,
        ),
      );
      view.dispatchPointerData(
        const ui.PointerData(
          change: ui.PointerChange.up,
          physicalX: 35.0,
          physicalY: 35.0,
        ),
      );
      view.renderer.reconcile();

      expect(currentState, isNotNull);
      expect(currentState!.isCollapsed, isFalse);

      view.unmount();
    });

    testWidgets(
      'PointerScrollEvent updates 2D viewport scroll offset without altering'
      ' selection',
      (tester) async {
        EditorStateSnapshot? currentState;
        final node = FocusNode();
        FocusManager? focusManager;

        const initialSelection = EditorStateSnapshot(
          text: 'Line 1\nLine 2\nLine 3\nLine 4\nLine 5\nLine 6\nLine 7',
          selectionBase: 0,
          selectionExtent: 0,
        );

        final app = MockComponent(
          onCapture: (fm) => focusManager = fm,
          child: TextEdit(
            initialText:
                'Line 1\nLine 2\nLine 3\nLine 4\nLine 5\nLine 6\nLine 7',
            focusNode: node,
            minLines: 3,
            maxLines: 3,
            value: initialSelection,
            onChanged: (s) => currentState = s,
          ),
        );

        view.mount(app, host: mockHost);
        view.renderer.reconcile();
        focusManager!.requestFocus(node);
        view.renderer.reconcile();

        // Dispatch pointer scroll event (scroll down by 40px)
        view.dispatchPointerData(
          const ui.PointerData(
            change: ui.PointerChange.hover,
            physicalX: 35.0,
            physicalY: 35.0,
            signalKind: ui.PointerSignalKind.scroll,
            scrollDeltaY: 40.0,
          ),
        );
        view.renderer.reconcile();

        // Selection remains untouched (scroll does not change text selection)
        final effectiveState = currentState ?? initialSelection;
        expect(effectiveState.selectionBase, equals(0));
        expect(effectiveState.selectionExtent, equals(0));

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

        final painter = findPainter();
        expect(painter.scrollOffset.dy, greaterThan(0.0));

        view.unmount();
      },
    );

    testWidgets('Vertical caret auto-scrolling updates Y viewport offset', (
      tester,
    ) async {
      EditorStateSnapshot? currentState;
      final node = FocusNode();
      FocusManager? focusManager;

      final app = MockComponent(
        onCapture: (fm) => focusManager = fm,
        child: TextEdit(
          initialText: 'Line 1\nLine 2\nLine 3\nLine 4\nLine 5',
          focusNode: node,
          minLines: 2,
          maxLines: 2,
          onChanged: (s) => currentState = s,
        ),
      );

      view.mount(app, host: mockHost);
      view.renderer.reconcile();
      focusManager!.requestFocus(node);
      view.renderer.reconcile();

      // Press Arrow Down to navigate down lines past visible viewport
      view.dispatchKeyData(
        ui.KeyData(
          type: ui.KeyEventType.down,
          logical: LogicalKeyboardKey.arrowDown.keyId,
          physical: 0,
          timeStamp: Duration.zero,
          character: '',
          synthesized: false,
        ),
      );
      view.renderer.reconcile();

      view.dispatchKeyData(
        ui.KeyData(
          type: ui.KeyEventType.down,
          logical: LogicalKeyboardKey.arrowDown.keyId,
          physical: 0,
          timeStamp: Duration.zero,
          character: '',
          synthesized: false,
        ),
      );
      view.renderer.reconcile();

      expect(currentState, isNotNull);
      expect(currentState!.selectionBase, greaterThan(0));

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

      final painter = findPainter();
      expect(painter.scrollOffset.dy, greaterThan(0.0));

      view.unmount();
    });

    testWidgets(
      'Caret blink / periodic re-render preserves scroll offset on multiline TextEdit',
      (tester) async {
        final node = FocusNode();
        FocusManager? focusManager;

        const text = 'Line 1\nLine 2\nLine 3\nLine 4\nLine 5\nLine 6\nLine 7';
        const initialSelection = EditorStateSnapshot(
          text: text,
          selectionBase: text.length,
          selectionExtent: text.length,
        );

        final app = MockComponent(
          onCapture: (fm) => focusManager = fm,
          child: TextEdit(
            initialText: text,
            focusNode: node,
            minLines: 3,
            maxLines: 3,
            value: initialSelection,
          ),
        );

        view.mount(app, host: mockHost);
        view.renderer.reconcile();
        focusManager!.requestFocus(node);
        view.renderer.reconcile();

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

        final initialScrollY = findPainter().scrollOffset.dy;
        expect(initialScrollY, greaterThan(0.0));

        // Reconcile again (simulating caret blink re-render)
        view.renderer.reconcile();

        final subsequentScrollY = findPainter().scrollOffset.dy;
        expect(subsequentScrollY, equals(initialScrollY));

        view.unmount();
      },
    );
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
