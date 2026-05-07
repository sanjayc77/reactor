import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import 'render.dart';

/// A widget that renders a single-style string of text.
class Text extends StatelessWidget {
  final String text;
  final TextStyle? style;

  const Text(
    this.text, {
    super.key,
    this.style,
  });

  @override
  get props => (text, style);

  @override
  Component? build() {
    final constraints = useContext(constraintsContext);
    final theme = useContext(themeContext);
    final defaultStyle = useContext(defaultTextStyleContext);

    final paragraph = useMemo(() {
      // 1. Resolve effective style
      // Priority: explicit style > DefaultTextStyle > Theme bodyMedium
      final effectiveStyle =
          theme.textTheme.bodyMedium.merge(defaultStyle).merge(style);

      final resolvedColor = theme.resolve(effectiveStyle.color);

      final pb = ui.ParagraphBuilder(ui.ParagraphStyle(
        fontSize: effectiveStyle.fontSize ?? 14.0,
        fontWeight: effectiveStyle.fontWeight,
        fontStyle: effectiveStyle.fontStyle,
        fontFamily: effectiveStyle.fontFamily ??
            const String.fromEnvironment('DEFAULT_FONT_FAMILY',
                defaultValue: 'Arial'),
        height: effectiveStyle.height,
      ))
        ..pushStyle(ui.TextStyle(
          color: resolvedColor,
          fontSize: effectiveStyle.fontSize,
          fontWeight: effectiveStyle.fontWeight,
          fontStyle: effectiveStyle.fontStyle,
          fontFamily: effectiveStyle.fontFamily ??
              const String.fromEnvironment('DEFAULT_FONT_FAMILY',
                  defaultValue: 'Arial'),
          letterSpacing: effectiveStyle.letterSpacing,
        ))
        ..addText(text);

      return pb.build()
        ..layout(ui.ParagraphConstraints(width: constraints.maxWidth));
    }, [text, style, defaultStyle, theme, constraints.maxWidth]);

    return Render(
      measure: (children) => Layout(
        size: ui.Size(paragraph.longestLine, paragraph.height),
      ),
      draw: (canvas, offset, layout, theme) {
        canvas.drawParagraph(paragraph, offset);
      },
    );
  }
}
