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
  Component? build() {
    final constraints = useContext(constraintsContext);

    final paragraph = useMemo(() {
      final effectiveStyle = style ?? const TextStyle();
      
      final pb = ui.ParagraphBuilder(ui.ParagraphStyle(
        fontSize: effectiveStyle.fontSize ?? 14.0,
        fontWeight: effectiveStyle.fontWeight,
        fontStyle: effectiveStyle.fontStyle,
        fontFamily: effectiveStyle.fontFamily ?? 
            const String.fromEnvironment('DEFAULT_FONT_FAMILY', defaultValue: 'Arial'),
        height: effectiveStyle.height,
      ))
        ..pushStyle(ui.TextStyle(
          color: effectiveStyle.color ?? const ui.Color(0xFF000000),
          fontSize: effectiveStyle.fontSize,
          fontWeight: effectiveStyle.fontWeight,
          fontStyle: effectiveStyle.fontStyle,
          fontFamily: effectiveStyle.fontFamily ?? 
              const String.fromEnvironment('DEFAULT_FONT_FAMILY', defaultValue: 'Arial'),
          letterSpacing: effectiveStyle.letterSpacing,
        ))
        ..addText(text);

      return pb.build()
        ..layout(ui.ParagraphConstraints(width: constraints.maxWidth));
    }, [text, style, constraints.maxWidth]);

    return Render(
      measure: (children) => Layout(
        size: ui.Size(paragraph.longestLine, paragraph.height),
      ),
      draw: (canvas, offset, layout) {
        canvas.drawParagraph(paragraph, offset);
      },
    );
  }
}
