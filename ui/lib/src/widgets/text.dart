import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';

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
  Map<String, dynamic> toDebugJSON() => {
        ...super.toDebugJSON(),
        'text': text,
        'style': style.toString(),
      };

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

      final pb = ui.ParagraphBuilder(effectiveStyle.toParagraphStyle())
        ..pushStyle(effectiveStyle.toTextStyle(color: resolvedColor))
        ..addText(text);

      return pb.build()
        ..layout(ui.ParagraphConstraints(width: constraints.maxWidth));
    }, [text, style, defaultStyle, theme, constraints.maxWidth]);

    return Render(
      measure: (children) => Layout(
        size: ui.Size(paragraph.longestLine, paragraph.height),
        painter: TextPainter(paragraph),
      ),
    );
  }
}

class TextPainter extends Painter {
  final ui.Paragraph paragraph;

  const TextPainter(this.paragraph);

  @override
  void draw(
      ui.Canvas canvas, ui.Offset offset, Layout layout, ThemeData theme) {
    canvas.drawParagraph(paragraph, offset);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TextPainter && paragraph == other.paragraph);

  @override
  int get hashCode => paragraph.hashCode;
}
