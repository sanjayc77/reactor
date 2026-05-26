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
      measure: (children) => TextLayout(
        size: ui.Size(paragraph.longestLine, paragraph.height),
        paragraph: paragraph,
      ),
    );
  }
}

class TextLayout extends Layout {
  final ui.Paragraph paragraph;

  const TextLayout({
    required super.size,
    required this.paragraph,
    super.offset,
    super.children,
    super.data,
    super.transform,
    super.opacity,
    super.isLayer = false,
    super.theme,
  });

  @override
  DrawCallback? get draw => _draw;

  void _draw(
      ui.Canvas canvas, ui.Offset offset, Layout layout, ThemeData theme) {
    canvas.drawParagraph(paragraph, offset);
  }

  @override
  TextLayout copyWith({
    ui.Size? size,
    ui.Offset? offset,
    List<Layout>? children,
    LayoutData? data,
    DrawCallback? draw,
    Matrix4? transform,
    double? opacity,
    bool? isLayer,
    ThemeData? theme,
  }) {
    return TextLayout(
      size: size ?? this.size,
      offset: offset ?? this.offset,
      paragraph: paragraph,
      children: children ?? this.children,
      data: data ?? this.data,
      transform: transform ?? this.transform,
      opacity: opacity ?? this.opacity,
      isLayer: isLayer ?? this.isLayer,
      theme: theme ?? this.theme,
    );
  }

  @override
  bool operator ==(Object other) =>
      super == other && other is TextLayout && paragraph == other.paragraph;

  @override
  int get hashCode => Object.hash(super.hashCode, paragraph);
}
