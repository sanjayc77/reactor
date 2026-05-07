import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import 'render.dart';

/// A widget that renders text with multiple styles.
class RichText extends StatelessWidget {
  final TextSpan text;

  const RichText({
    super.key,
    required this.text,
  });

  @override
  get props => (text,);

  @override
  Component? build() {
    final constraints = useContext(constraintsContext);
    final theme = useContext(themeContext);
    final defaultStyle = useContext(defaultTextStyleContext);

    final paragraph = useMemo(() {
      final rootStyle = theme.textTheme.bodyMedium.merge(defaultStyle);

      final pb = ui.ParagraphBuilder(ui.ParagraphStyle(
        fontSize: text.style?.fontSize ?? rootStyle.fontSize ?? 14.0,
        fontWeight: text.style?.fontWeight ?? rootStyle.fontWeight,
        fontStyle: text.style?.fontStyle ?? rootStyle.fontStyle,
        fontFamily: text.style?.fontFamily ??
            rootStyle.fontFamily ??
            const String.fromEnvironment('DEFAULT_FONT_FAMILY',
                defaultValue: 'Arial'),
        height: text.style?.height ?? rootStyle.height,
      ));

      _buildSpan(pb, text, rootStyle, theme);

      return pb.build()
        ..layout(ui.ParagraphConstraints(width: constraints.maxWidth));
    }, [text, defaultStyle, theme, constraints.maxWidth]);

    return Render(
      measure: (children) => Layout(
        size: ui.Size(paragraph.longestLine, paragraph.height),
      ),
      draw: (canvas, offset, layout, theme) {
        canvas.drawParagraph(paragraph, offset);
      },
    );
  }

  void _buildSpan(ui.ParagraphBuilder pb, TextSpan span, TextStyle? parentStyle,
      ThemeData theme) {
    // Merge styles: child style overrides parent style
    final style = parentStyle?.merge(span.style) ?? span.style;

    if (style != null) {
      pb.pushStyle(ui.TextStyle(
        color: theme.resolve(style.color),
        fontSize: style.fontSize,
        fontWeight: style.fontWeight,
        fontStyle: style.fontStyle,
        fontFamily: style.fontFamily ??
            const String.fromEnvironment('DEFAULT_FONT_FAMILY',
                defaultValue: 'Arial'),
        letterSpacing: style.letterSpacing,
      ));
    }

    if (span.text != null) {
      pb.addText(span.text!);
    }

    if (span.children != null) {
      for (final child in span.children!) {
        _buildSpan(pb, child, style, theme);
      }
    }

    if (style != null) {
      pb.pop();
    }
  }
}
