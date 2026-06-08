import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_ui/src/services/developer.dart';

void main() {
  group('reactor_ui Debugging and Inspection Support', () {
    test('built-in type toString overrides', () {
      final blackStr = const ui.Color(0xFF000000).toString();
      final blueStr = const ui.Color(0xFF0000FF).toString();
      final redStr = const ui.Color(0xFFFF0000).toString();
      final whiteStr = const ui.Color(0xFFFFFFFF).toString();

      // 1. EdgeInsets
      expect(
        const EdgeInsets.all(10.0).toString(),
        equals('EdgeInsets(10.0, 10.0, 10.0, 10.0)'),
      );

      // 2. Alignment
      expect(
        const Alignment(-1.0, 1.0).toString(),
        equals('Alignment(-1.0, 1.0)'),
      );

      // 3. BorderRadius
      expect(
        const BorderRadius.circular(5.0).toString(),
        equals('BorderRadius(5.0, 5.0, 5.0, 5.0)'),
      );

      // 4. BoxShadow
      expect(
        const BoxShadow(
          color: ui.Color(0xFF000000),
          offset: ui.Offset(2, 2),
          blurRadius: 4.0,
          spreadRadius: 1.0,
        ).toString(),
        equals(
          'BoxShadow(color: $blackStr, offset: Offset(2.0, 2.0), '
          'blur: 4.0, spread: 1.0)',
        ),
      );

      // 5. BorderSide
      expect(
        const BorderSide(color: ui.Color(0xFF0000FF), width: 2.0).toString(),
        equals('BorderSide(color: $blueStr, width: 2.0)'),
      );

      // 6. Border
      expect(
        Border.all(color: const ui.Color(0xFF0000FF), width: 2.0).toString(),
        equals('Border(top: BorderSide(color: $blueStr, width: 2.0), '
            'right: BorderSide(color: $blueStr, width: 2.0), '
            'bottom: BorderSide(color: $blueStr, width: 2.0), '
            'left: BorderSide(color: $blueStr, width: 2.0))'),
      );

      // 7. BoxDecoration
      expect(
        BoxDecoration(
          color: const ui.Color(0xFFFF0000),
          border: Border.all(color: const ui.Color(0xFF0000FF), width: 2.0),
        ).toString(),
        equals('BoxDecoration(color: $redStr, '
            'border: Border(top: BorderSide(color: $blueStr, width: 2.0), '
            'right: BorderSide(color: $blueStr, width: 2.0), '
            'bottom: BorderSide(color: $blueStr, width: 2.0), '
            'left: BorderSide(color: $blueStr, width: 2.0)), '
            'borderRadius: null, '
            'boxShadow: null, '
            'gradient: null)'),
      );

      // 8. TextStyle
      expect(
        const TextStyle(
          color: ui.Color(0xFFFFFFFF),
          fontSize: 16.0,
          fontWeight: ui.FontWeight.bold,
          fontFamily: 'Roboto',
        ).toString(),
        equals(
          'TextStyle(color: $whiteStr, fontSize: 16.0, '
          'fontWeight: FontWeight.w700, fontFamily: Roboto)',
        ),
      );

      // 9. ColorScheme
      expect(
        ColorScheme.light().toString(),
        contains('ColorScheme(primary: Color('),
      );

      // 10. StackLayoutData
      expect(
        const StackLayoutData(left: 10, top: 20, width: 100).toString(),
        equals(
          'StackLayoutData(l: 10.0, t: 20.0, r: null, b: null, '
          'w: 100.0, h: null)',
        ),
      );

      // 11. FlexLayoutData
      expect(
        const FlexLayoutData(flex: 2, fit: FlexFit.tight).toString(),
        equals('FlexLayoutData(flex: 2, fit: FlexFit.tight)'),
      );
    });

    testWidgets('toDebugJSON widget implementations and snapshotting',
        (tester) async {
      final redStr = const ui.Color(0xFFFF0000).toString();

      final root = Theme(
        data: ThemeData.dark(),
        child: const Box(
          key: .local('my-box'),
          color: ui.Color(0xFFFF0000),
          size: ui.Size(120.0, 120.0),
          child: Align(
            alignment: Alignment.center,
            child: SizedBox(
              width: 80.0,
              height: 80.0,
              child: Padding(
                padding: EdgeInsets.all(5.0),
                child: Text(
                  'Hello Debug',
                  key: .local('my-text'),
                  style: TextStyle(fontSize: 12.0),
                ),
              ),
            ),
          ),
        ),
      );

      // Use a Gather to capture layed out result
      final app = ContextProvider(
        context: constraintsContext,
        value: const BoxConstraints(maxWidth: 500, maxHeight: 500),
        child: Gather<Layout>(
          children: [root],
          then: (results) {
            return null;
          },
        ),
      );

      final reconciler = reconcile(app);
      reconciler.reconcile();

      // Find Box fiber
      final boxFiber = findComponentWithKey(
        reconciler.rootFiber,
        const Key.local('my-box'),
      );
      expect(boxFiber, isNotNull);
      expect(boxFiber!.component, isA<Box>());

      // Verify toDebugJSON outputs for Box
      final boxJson = boxFiber.component.toDebugJSON();
      expect(boxJson['color'], equals(redStr));
      expect(boxJson['size'], equals('Size(120.0, 120.0)'));

      // Find Text fiber
      final textFiber = findComponentWithKey(
        reconciler.rootFiber,
        const Key.local('my-text'),
      );
      expect(textFiber, isNotNull);
      expect(textFiber!.component, isA<Text>());

      // Verify toDebugJSON outputs for Text
      final textJson = textFiber.component.toDebugJSON();
      expect(textJson['text'], equals('Hello Debug'));
      expect(textJson['style'], contains('fontSize: 12.0'));

      // Verify overall snapshot structure contains child values
      final snapshot = snapshotFiberTree(reconciler.rootFiber);
      expect(snapshot['id'], equals(reconciler.rootFiber.id));

      // Test captureComponentAsImage
      final image = captureComponentAsImage(boxFiber);
      expect(image, isNotNull);
      expect(image!.width, equals(120));
      expect(image.height, equals(120));

      // Safe clean up
      image.dispose();
    });

    test('toDebugJSON retains null properties as "null" strings', () {
      final box = const Box(color: ui.Color(0xFFFF0000), size: null);
      expect(box.toDebugJSON()['size'], equals('null'));

      final text = const Text('Hello', style: null);
      expect(text.toDebugJSON()['style'], equals('null'));

      final render = const Render(constraints: null);
      expect(render.toDebugJSON()['constraints'], equals('null'));

      final transform = Transform.translate(
        offset: const ui.Offset(10, 10),
        child: const SizedBox(width: 10),
      );
      expect(transform.toDebugJSON()['alignment'], equals('null'));
      expect(transform.toDebugJSON()['origin'], equals('null'));
    });
  });
}
