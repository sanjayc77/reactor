import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_ui/reactor_ui.dart';

const btn = StyleClass('btn');
const btnPrimary = StyleClass('btnPrimary');
const btnDanger = StyleClass('btnDanger');
const customCard = StyleClass('customCard');
const customText = StyleClass('customText');

class TestStyleSheet extends StyleSheet {
  TestStyleSheet()
    : super({
        btn: const Style(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          background: ui.Color(0xFFCCCCCC),
          borderRadius: 8.0,
        ),
        btnPrimary: const Style(background: ui.Color(0xFF2196F3)),
        btnDanger: const Style(background: ui.Color(0xFFFF0000)),
        customCard: const Style(
          background: ui.Color(0xFFFFFFFF),
          padding: EdgeInsets.all(24.0),
        ),
        // Match by ID
        Selector.id('special-btn'): const Style(
          background: ui.Color(0xFF00FF00),
        ),
        // Match by widget type
        Selector.widget<Box>(): const Style(borderRadius: 4.0),
        // Compound selector: btnDanger on a Box
        btnDanger & Selector.widget<Box>(): const Style(
          border: Border(
            top: BorderSide(color: ui.Color(0xFFFF0000), width: 2.0),
            right: BorderSide(color: ui.Color(0xFFFF0000), width: 2.0),
            bottom: BorderSide(color: ui.Color(0xFFFF0000), width: 2.0),
            left: BorderSide(color: ui.Color(0xFFFF0000), width: 2.0),
          ),
        ),
        // Child selector: Column > Box
        Selector.widget<Column>() > Selector.widget<Box>(): const Style(
          padding: EdgeInsets.all(10.0),
        ),
        // Descendant selector: Column >> Text
        Selector.widget<Column>() >> Selector.widget<Text>(): const Style(
          textStyle: TextStyle(color: ui.Color(0xFF0000FF)),
        ),
        // Sibling selector: Box + Button
        Selector.widget<Box>() + Selector.widget<Button>(): const Style(
          padding: EdgeInsets.only(left: 30.0),
        ),
        // nth-child (odd child positions)
        Selector.nth((pos) => pos % 2 == 1): const Style(
          background: ui.Color(0xFFFFFF00),
        ),
        // nth-of-type (2nd Box component)
        Selector.nthOfType<Box>((pos) => pos == 2): const Style(
          background: ui.Color(0xFF00FFFF),
        ),
      });
}

void main() {
  group('reactor_ui Styling & StyleSheet', () {
    test('Style constructor properties', () {
      const style = Style(
        padding: EdgeInsets.all(8),
        background: ui.Color(0xFF111111),
        borderRadius: 4.0,
        align: Alignment.center,
      );

      expect(style.padding, const EdgeInsets.all(8));
      expect(style.background, const ui.Color(0xFF111111));
      expect(style.borderRadius, 4.0);
      expect(style.align, Alignment.center);
    });

    test('Style equality & hashCode', () {
      const styleA = Style(
        padding: EdgeInsets.all(8),
        background: ui.Color(0xFF111111),
      );
      const styleB = Style(
        padding: EdgeInsets.all(8),
        background: ui.Color(0xFF111111),
      );
      const styleC = Style(
        padding: EdgeInsets.all(12),
        background: ui.Color(0xFF111111),
      );

      expect(styleA, styleB);
      expect(styleA.hashCode, styleB.hashCode);
      expect(styleA, isNot(styleC));
    });

    test('Style.merge combines fields with last-write-wins', () {
      const styleA = Style(
        padding: EdgeInsets.all(8),
        background: ui.Color(0xFF111111),
        borderRadius: 4.0,
      );
      const styleB = Style(
        background: ui.Color(0xFFFFFFFF),
        align: Alignment.center,
      );
      final merged = styleA.merge(styleB);

      // styleB overrides background, adds align
      expect(merged.padding, const EdgeInsets.all(8));
      expect(merged.background, const ui.Color(0xFFFFFFFF));
      expect(merged.borderRadius, 4.0);
      expect(merged.align, Alignment.center);
    });

    test('Style operator + is equivalent to merge', () {
      const styleA = Style(background: ui.Color(0xFFFFFFFF));
      const styleB = Style(padding: EdgeInsets.all(8));
      final merged = styleA + styleB;

      expect(merged.background, const ui.Color(0xFFFFFFFF));
      expect(merged.padding, const EdgeInsets.all(8));
    });

    test('Style.merge identity and empty optimizations', () {
      const style = Style(background: ui.Color(0xFF111111));

      // merge with self returns self
      expect(identical(style.merge(style), style), isTrue);

      // merge with empty returns self
      expect(identical(style.merge(const Style()), style), isTrue);

      // empty merge with style returns style
      expect(identical(const Style().merge(style), style), isTrue);
    });

    test('Style.isEmpty', () {
      expect(const Style().isEmpty, isTrue);
      expect(const Style(background: ui.Color(0xFF000000)).isEmpty, isFalse);
    });

    test('Style.resolvedConstraints with width and height', () {
      const style = Style(width: 50, height: 60);
      expect(
        style.resolvedConstraints,
        const BoxConstraints(
          minWidth: 50,
          maxWidth: 50,
          minHeight: 60,
          maxHeight: 60,
        ),
      );
    });

    test('Style.resolvedConstraints merges with explicit constraints', () {
      const style = Style(
        constraints: BoxConstraints(maxWidth: 200),
        width: 50,
      );
      expect(
        style.resolvedConstraints,
        const BoxConstraints(
          minWidth: 50,
          maxWidth: 50,
          minHeight: 0,
          maxHeight: double.infinity,
        ),
      );
    });

    test('Style.resolvedConstraints returns constraints when no w/h', () {
      const style = Style(constraints: BoxConstraints(maxWidth: 200));
      expect(style.resolvedConstraints, const BoxConstraints(maxWidth: 200));
    });

    testWidgets('StyleSheet selector matching and specificity resolution', (
      tester,
    ) async {
      final view = TestView(
        viewId: 0,
        physicalSize: const ui.Size(400, 400),
        devicePixelRatio: 1.0,
      );
      final host = MockHost(view);

      final app = ContextProvider<StyleSheet?>(
        context: styleSheetContext,
        value: TestStyleSheet(),
        child: const Align(
          alignment: Alignment.topLeft,
          child: Column(
            children: [
              Box(
                key: LocalKey('special-btn'),
                classes: [btn],
                child: Text('Special Button'),
              ),
              Box(classes: [btnDanger], child: Text('Danger Box')),
              Button(classes: [btn], label: 'Click me'),
            ],
          ),
        ),
      );

      view.mount(app, host: host);
      view.renderer.reconcile();

      // Find children in layout tree
      final rootLayout = view.layout!;
      final alignLayout = rootLayout.children![0];
      final columnLayout = alignLayout.children![0];

      // Sibling 1: Box with key: special-btn, classes: btn
      // Sibling index: 1 (1-based position = 1). Since pos=1 is odd, matches
      // .nth(odd) -> background: yellow.
      // Matches .id('special-btn') (specificity (1,0,0)) -> background: green
      // (0xFF00FF00) (wins over classes).
      // Matches .style(btn) (specificity (0,1,0)) -> padding: 16x12,
      // background: 0xFFCCCCCC.
      // Matches .widget<Box>() (specificity (0,0,1)) -> borderRadius: 4.0.
      // Matches Column > Box -> padding: 10.0 (overrides 16x12 padding because
      // Column > Box is specificity (0,0,2) vs (0,1,0)).
      // Combined resolved background is green (0xFF00FF00) because ID wins.
      final box1Layout = columnLayout.children![0];
      final mockBox1Painter = box1Layout.painter as StylePainter?;
      expect(mockBox1Painter, isNotNull);
      expect(mockBox1Painter!.color, const ui.Color(0xFF00FF00));
      expect(mockBox1Painter.borderRadius, 8.0);

      // Sibling 2: Box with classes: btnDanger
      // Sibling index: 2 (1-based position = 2). pos=2 is even, matches
      // .nthOfType<Box>(pos == 2) -> background: cyan (0xFF00FFFF).
      // Matches compound .style(btnDanger) & .widget<Box>() -> border: red
      // (specificity (0,1,1)).
      // Matches Column > Box -> padding: 10.0.
      final box2Layout = columnLayout.children![1];
      final mockBox2Painter = box2Layout.painter as StylePainter?;
      expect(mockBox2Painter, isNotNull);
      expect(mockBox2Painter!.color, const ui.Color(0xFF00FFFF));
      expect(mockBox2Painter.border, isNotNull);
      expect(mockBox2Painter.border!.top.color, const ui.Color(0xFFFF0000));

      // Sibling 3: Button with classes: btn
      // Sibling index: 3 (pos=3). Matches .nth(odd) -> background: yellow
      // (0xFFFFFF00).
      // Matches Box + Button adjacent sibling -> padding: left 30.0.
      // Matches .style(btn) -> padding: 16x12, background: 0xFFCCCCCC.
      // Fallback default style for button is Color(0xFF2196F3), overridden by
      // style rules.
      final buttonLayout = columnLayout.children![2];
      // Button builds into Box inside its render, which is wrapped in Styled
      final buttonBoxPainter = buttonLayout.painter as StylePainter?;
      expect(buttonBoxPainter, isNotNull);
      expect(
        buttonBoxPainter!.color,
        const ui.Color(0xFFFFFF00),
      ); // odd nth-child wins
    });
  });
}
