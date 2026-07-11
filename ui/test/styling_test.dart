import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_ui/reactor_ui.dart';

enum AppStyle { btn, btnPrimary, btnDanger, customCard, customText }

class TestStyleSheet extends StyleSheet<AppStyle> {
  TestStyleSheet()
    : super({
        .style(.btn): .padding(
          const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ).background(const ui.Color(0xFFCCCCCC)).borderRadius(8.0),
        .style(.btnPrimary): .background(const ui.Color(0xFF2196F3)),
        .style(.btnDanger): .background(const ui.Color(0xFFFF0000)),
        .style(.customCard): .background(
          const ui.Color(0xFFFFFFFF),
        ).padding(const EdgeInsets.all(24.0)),
        // Match by ID
        .id('special-btn'): .background(const ui.Color(0xFF00FF00)),
        // Match by widget type
        .widget<Box>(): .borderRadius(4.0),
        // Compound selector: btn Danger on a Box (using Selector explicitly
        // to satisfy operator type inference)
        Selector.style(AppStyle.btnDanger) & .widget<Box>(): .border(
          color: const ui.Color(0xFFFF0000),
          width: 2.0,
        ),
        // Child selector: Column > Box
        Selector.widget<Column>() > .widget<Box>(): .padding(
          const EdgeInsets.all(10.0),
        ),
        // Descendant selector: Column >> Text
        Selector.widget<Column>() >> .widget<Text>(): .textStyle(
          const TextStyle(color: ui.Color(0xFF0000FF)),
        ),
        // Sibling selector: Box + Button
        Selector.widget<Box>() + .widget<Button>(): .padding(
          const EdgeInsets.only(left: 30.0),
        ),
        // nth-child (odd child positions)
        .nth((pos) => pos % 2 == 1): .background(const ui.Color(0xFFFFFF00)),
        // nth-of-type (2nd Box component)
        .nthOfType<Box>((pos) => pos == 2): .background(
          const ui.Color(0xFF00FFFF),
        ),
      });
}

void main() {
  group('reactor_ui Styling & StyleSheet', () {
    test('Style modifier chaining', () {
      final Style style = .padding(
        const EdgeInsets.all(8),
      ).background(const ui.Color(0xFF111111));

      expect(style.tags.length, 2);
      expect(style.tags[0], const Tag(padding: EdgeInsets.all(8)));
      expect(style.tags[1], const Tag(color: ui.Color(0xFF111111)));
    });

    test('Style operator + merges tags', () {
      final Style styleA = .background(const ui.Color(0xFFFFFFFF));
      final Style styleB = .padding(const EdgeInsets.all(8));
      final Style merged = styleA + styleB;

      expect(merged.tags.length, 2);
      expect(merged.tags[0], const Tag(color: ui.Color(0xFFFFFFFF)));
      expect(merged.tags[1], const Tag(padding: EdgeInsets.all(8)));
    });

    test('Style static factory methods shorthand', () {
      expect(
        Style.padding(const EdgeInsets.all(4)).tags.first,
        const Tag(padding: EdgeInsets.all(4)),
      );
      expect(
        Style.background(const ui.Color(0xFF000000)).tags.first,
        const Tag(color: ui.Color(0xFF000000)),
      );
      expect(
        Style.align(Alignment.center).tags.first,
        const AlignTag(Alignment.center),
      );
      expect(Style.borderRadius(4.0).tags.first, const Tag(borderRadius: 4.0));
      expect(
        Style.border(color: const ui.Color(0xFF111111), width: 2.0).tags.first,
        Tag.border(Border.all(color: const ui.Color(0xFF111111), width: 2.0)),
      );
      expect(
        Style.textStyle(const TextStyle(fontSize: 10)).tags.first,
        const Tag(textStyle: TextStyle(fontSize: 10)),
      );
      expect(
        Style.constraints(const BoxConstraints(maxWidth: 10)).tags.first,
        const Tag(constraints: BoxConstraints(maxWidth: 10)),
      );
      expect(
        Style.size(width: 50, height: 60).tags.first,
        const Tag(
          constraints: BoxConstraints(
            minWidth: 50,
            maxWidth: 50,
            minHeight: 60,
            maxHeight: 60,
          ),
        ),
      );
      expect(
        Style.boxShadow(const [BoxShadow(blurRadius: 2)]).tags.first,
        const Tag(boxShadow: [BoxShadow(blurRadius: 2)]),
      );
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
                classes: [AppStyle.btn],
                child: Text('Special Button'),
              ),
              Box(classes: [AppStyle.btnDanger], child: Text('Danger Box')),
              Button(classes: [AppStyle.btn], label: 'Click me'),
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
