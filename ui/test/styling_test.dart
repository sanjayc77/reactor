import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_ui/reactor_ui.dart';

enum AppStyle { btn, btnPrimary, btnDanger, customCard }

class TestStyleSheet extends StyleSheet {
  const TestStyleSheet();

  @override
  Style getStyle(Object selector) {
    if (selector is! AppStyle) return const Style();
    switch (selector) {
      case AppStyle.btn:
        return const Style(
          tags: [
            Tag(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: ui.Color(0xFFCCCCCC),
              borderRadius: 8.0,
            ),
          ],
        );
      case AppStyle.btnPrimary:
        return const Style(tags: [Tag(color: ui.Color(0xFF2196F3))]);
      case AppStyle.btnDanger:
        return const Style(tags: [Tag(color: ui.Color(0xFFFF0000))]);
      case AppStyle.customCard:
        return const Style(
          tags: [
            Tag.background(ui.Color(0xFFFFFFFF)),
            Tag.padding(EdgeInsets.all(24.0)),
          ],
        );
    }
  }
}

void main() {
  group('reactor_ui Styling & StyleSheet', () {
    test('Style list extension maps classes into Style', () {
      final style = <AppStyle>[AppStyle.btn, AppStyle.btnPrimary].styles;
      expect(style.classes, [AppStyle.btn, AppStyle.btnPrimary]);
      expect(style.id, isNull);
      expect(style.tags, isEmpty);
    });

    test('Style operator + merges selectors and tags', () {
      final styleA = const Style(id: 'card-1', classes: [AppStyle.customCard]);
      final styleB = const Style(
        classes: [AppStyle.btnPrimary],
      ).padding(const EdgeInsets.all(8));
      final merged = styleA + styleB;

      expect(merged.id, 'card-1');
      expect(merged.classes, [AppStyle.customCard, AppStyle.btnPrimary]);
      expect(merged.tags.length, 1);
      expect(merged.tags.first, const Tag(padding: EdgeInsets.all(8)));
    });

    test('StyleSheet specificity resolution', () {
      final stylesheet = const TestStyleSheet();

      // Class only
      final btnClassStyle = stylesheet.resolveTag<Tag>(
        <AppStyle>[AppStyle.btn].styles,
      );
      expect(btnClassStyle, isNotNull);
      expect(btnClassStyle!.color, const ui.Color(0xFFCCCCCC));
      expect(
        btnClassStyle.padding,
        const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      );
      expect(btnClassStyle.borderRadius, 8.0);

      // Class overlay (classes < element ID < inline)
      final primaryBtnStyle = stylesheet.resolveTag<Tag>(
        <AppStyle>[AppStyle.btn, AppStyle.btnPrimary].styles,
      );
      expect(primaryBtnStyle, isNotNull);
      expect(primaryBtnStyle!.color, const ui.Color(0xFF2196F3));
      expect(
        primaryBtnStyle.padding,
        const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      );

      // Inline overrides (merging using direct Tag in tags)
      final customInlineStyle = stylesheet.resolveTag<Tag>(
        const Style(
          classes: [AppStyle.btn],
          tags: [Tag(padding: EdgeInsets.all(20))],
        ),
      );
      expect(customInlineStyle, isNotNull);
      expect(customInlineStyle!.padding, const EdgeInsets.all(20));
      expect(customInlineStyle.color, const ui.Color(0xFFCCCCCC));
    });

    testWidgets('Styled auto-wires layout and decoration tags recursively', (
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
        value: const TestStyleSheet(),
        // Wrap in Align to loosen tight constraints from root
        child: const Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            styles: Style(classes: [AppStyle.customCard]),
            width: 100,
            height: 100,
          ),
        ),
      );

      view.mount(app, host: host);
      view.renderer.reconcile();

      expect(view.layout, isNotNull);
      expect(view.layout!.children, isNotNull);
      expect(view.layout!.children!.isNotEmpty, true);

      // root is _OverlayContainer (size 400x400)
      final rootLayout = view.layout!;
      expect(rootLayout.size, const ui.Size(400, 400));

      // first child of root is Align (size 400x400)
      final alignLayout = rootLayout.children![0];
      expect(alignLayout.size, const ui.Size(400, 400));

      // first child of Align is Box (size 148x148)
      final boxLayout = alignLayout.children![0];
      expect(boxLayout.size, const ui.Size(148, 148));
    });
  });
}
