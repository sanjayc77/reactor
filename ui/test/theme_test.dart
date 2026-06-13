import 'dart:ui' as ui;
import 'package:test/test.dart';
import 'package:reactor_ui/reactor_ui.dart';

void main() {
  test('Theme provides ThemeData through context', () {
    const customTheme = ThemeData(
      colors: ColorScheme(
        primary: ui.Color(0xFF0000FF),
        onPrimary: ui.Color(0xFFFFFFFF),
        secondary: ui.Color(0xFF0000FF),
        onSecondary: ui.Color(0xFFFFFFFF),
        accent: ui.Color(0xFF0000FF),
        onAccent: ui.Color(0xFFFFFFFF),
        background: ui.Color(0xFFFFFFFF),
        onBackground: ui.Color(0xFF000000),
        surface: ui.Color(0xFFFFFFFF),
        onSurface: ui.Color(0xFF000000),
        error: ui.Color(0xFFFF0000),
        onError: ui.Color(0xFFFFFFFF),
      ),
      textTheme: TextTheme(
        displayLarge: TextStyle(),
        displayMedium: TextStyle(),
        displaySmall: TextStyle(),
        headlineLarge: TextStyle(),
        headlineMedium: TextStyle(),
        headlineSmall: TextStyle(),
        titleLarge: TextStyle(),
        titleMedium: TextStyle(),
        titleSmall: TextStyle(),
        bodyLarge: TextStyle(),
        bodyMedium: TextStyle(),
        bodySmall: TextStyle(),
        labelLarge: TextStyle(),
        labelMedium: TextStyle(),
        labelSmall: TextStyle(),
      ),
    );

    late ThemeData capturedTheme;

    final root = Theme(
      data: customTheme,
      child: Fragment([
        HookBuilder(
          builder: () {
            capturedTheme = Theme.of();
            return null;
          },
        ),
      ]),
    );

    reconcile(root).reconcile();

    expect(capturedTheme, equals(customTheme));
  });

  test('DefaultTextStyle propagates and merges styles', () {
    const rootStyle = TextStyle(fontSize: 20, color: ui.Color(0xFFFF0000));
    const childStyle = TextStyle(fontWeight: ui.FontWeight.bold);

    late TextStyle capturedStyle;

    final root = DefaultTextStyle(
      style: rootStyle,
      child: DefaultTextStyle(
        style: childStyle,
        child: HookBuilder(
          builder: () {
            capturedStyle = DefaultTextStyle.of();
            return null;
          },
        ),
      ),
    );

    reconcile(root).reconcile();

    expect(capturedStyle.fontSize, equals(20));
    expect(capturedStyle.color, equals(const ui.Color(0xFFFF0000)));
    expect(capturedStyle.fontWeight, equals(ui.FontWeight.bold));
  });

  test('Text widget inherits from Theme and DefaultTextStyle', () {
    const theme = ThemeData(
      colors: ColorScheme(
        primary: ui.Color(0xFF0000FF),
        onPrimary: ui.Color(0xFFFFFFFF),
        secondary: ui.Color(0xFF0000FF),
        onSecondary: ui.Color(0xFFFFFFFF),
        accent: ui.Color(0xFF0000FF),
        onAccent: ui.Color(0xFFFFFFFF),
        background: ui.Color(0xFFFFFFFF),
        onBackground: ui.Color(0xFF000000),
        surface: ui.Color(0xFFFFFFFF),
        onSurface: ui.Color(0xFF000000),
        error: ui.Color(0xFFFF0000),
        onError: ui.Color(0xFFFFFFFF),
      ),
      textTheme: TextTheme(
        displayLarge: TextStyle(),
        displayMedium: TextStyle(),
        displaySmall: TextStyle(),
        headlineLarge: TextStyle(),
        headlineMedium: TextStyle(),
        headlineSmall: TextStyle(),
        titleLarge: TextStyle(),
        titleMedium: TextStyle(),
        titleSmall: TextStyle(),
        bodyLarge: TextStyle(),
        bodyMedium: TextStyle(),
        bodySmall: TextStyle(),
        labelLarge: TextStyle(),
        labelMedium: TextStyle(),
        labelSmall: TextStyle(),
      ),
    );
    const defaultStyle = TextStyle(color: ui.Color(0xFF00FF00));
    const explicitStyle = TextStyle(fontSize: 42);

    const root = Theme(
      data: theme,
      child: DefaultTextStyle(
        style: defaultStyle,
        child: Text("Hello", style: explicitStyle),
      ),
    );

    final reconciler = reconcile(root);
    expect(() => reconciler.reconcile(), returnsNormally);
  });

  test('Layout captures the active theme from Render', () {
    final customTheme = ThemeData.light();
    late Layout capturedLayout;

    final root = Theme(
      data: customTheme,
      child: Gather<Layout>(
        children: [
          Render(
            measure: (_) => const Layout(
              size: ui.Size(100, 100),
              painter: TestThemePainter(),
            ),
          ),
        ],
        then: (results) {
          capturedLayout = results.first;
          return null;
        },
      ),
    );

    reconcile(root).reconcile();

    expect(capturedLayout.theme, equals(customTheme));
  });
}

class TestThemePainter extends Painter {
  const TestThemePainter();

  @override
  void draw(
    ui.Canvas canvas,
    ui.Offset offset,
    Layout layout,
    ThemeData theme,
  ) {}

  @override
  bool operator ==(Object other) => other is TestThemePainter;

  @override
  int get hashCode => Object.hash(TestThemePainter, null);
}

/// A helper component to use hooks in a test
class HookBuilder extends StatelessWidget {
  final Component? Function() builder;
  const HookBuilder({super.key, required this.builder});

  @override
  Component? build() => builder();
}
