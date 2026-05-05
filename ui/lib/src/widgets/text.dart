import 'dart:ui';
import 'package:reactor_core/reactor_core.dart';
import 'framework.dart';
import 'widget.dart';

class Text extends StatelessWidget {
  final String text;
  final Color color;
  final double fontSize;
  final FontWeight fontWeight;
  final FontStyle fontStyle;

  const Text(
    this.text, {
    super.key,
    this.color = const Color(0xFF000000),
    this.fontSize = 14.0,
    this.fontWeight = FontWeight.normal,
    this.fontStyle = FontStyle.normal,
  });

  @override
  Component? build() {
    final constraints = useContext(constraintsContext);

    final paragraph = useMemo(() {
      final pb = ParagraphBuilder(ParagraphStyle(
        fontSize: fontSize,
        fontWeight: fontWeight,
        fontStyle: fontStyle,
      ))
        ..pushStyle(TextStyle(
          color: color,
          fontWeight: fontWeight,
          fontStyle: fontStyle,
        ))
        ..addText(text);

      return pb.build()
        ..layout(ParagraphConstraints(width: constraints.maxWidth));
    }, [text, color, fontSize, fontWeight, fontStyle, constraints.maxWidth]);

    return Render(
      measure: (children) => Layout(
        size: Size(paragraph.longestLine, paragraph.height),
      ),
      draw: (canvas, offset, layout) {
        canvas.drawParagraph(paragraph, offset);
      },
    );
  }
}
