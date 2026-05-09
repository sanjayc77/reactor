import 'dart:ui' as ui;
import 'package:characters/characters.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'render.dart';
import 'package:dart_pretext/dart_pretext.dart' as engine;
import 'text_engine.dart';

/// A widget that renders text with multiple styles using the Pretext engine.
class RichText extends StatelessWidget {
  final TextSpan text;
  final List<RichTextEffect>? effects;

  const RichText({
    super.key,
    required this.text,
    this.effects,
  });

  @override
  get props => (text, effects);

  @override
  Component? build() {
    final constraints = useContext(constraintsContext);
    final theme = useContext(themeContext);
    final defaultStyle = useContext(defaultTextStyleContext);
    final inheritedOpacity = useContext(opacityContext);

    final PreparedText prepared = useMemo(() {
      final engineInstance = TextEngine();
      final rootStyle = theme.textTheme.bodyMedium.merge(defaultStyle);
      return engineInstance.prepareRich(text, rootStyle);
    }, [text, defaultStyle, theme]);

    final (lines, totalHeight) = useMemo(() {
      final rootStyle = theme.textTheme.bodyMedium.merge(defaultStyle);
      final lineHeight =
          (rootStyle.height ?? 1.2) * (rootStyle.fontSize ?? 14.0);

      final List<(engine.LayoutLine, double)> lines = [];
      engine.LayoutCursor cursor =
          engine.LayoutCursor(segmentIndex: 0, graphemeIndex: 0);
      int lineIndex = 0;

      while (cursor.segmentIndex < prepared.enginePrepared.widths.length) {
        double currentMaxWidth = constraints.maxWidth;
        double currentOffsetX = 0.0;

        if (effects != null) {
          for (final effect in effects!) {
            final steering = effect.steer(lineIndex, cursor, constraints);
            if (steering != null) {
              if (steering.maxWidth < currentMaxWidth) {
                currentMaxWidth = steering.maxWidth;
              }
              if (steering.offsetX > currentOffsetX) {
                currentOffsetX = steering.offsetX;
              }
            }
          }
        }

        final nLine = engine.layoutNextLine(
          prepared.enginePrepared,
          cursor,
          currentMaxWidth,
        );
        if (nLine == null) break;

        lines.add((nLine, currentOffsetX));
        cursor = nLine.end;
        lineIndex++;
      }

      return (lines, lineIndex * lineHeight);
    }, [prepared, constraints.maxWidth, theme, defaultStyle, effects]);

    final paragraphs = useMemo(() {
      final List<(ui.Paragraph, ui.Offset)> paragraphs = [];
      final rootStyle = theme.textTheme.bodyMedium.merge(defaultStyle);
      final lineHeight =
          (rootStyle.height ?? 1.2) * (rootStyle.fontSize ?? 14.0);

      // Pre-calculate the root effective color for comparison
      final rootBaseColor = theme.resolve(rootStyle.color);
      final rootAlpha = rootBaseColor.a * inheritedOpacity;
      final rootColor = rootBaseColor.withValues(alpha: rootAlpha);

      for (int i = 0; i < lines.length; i++) {
        final (line, offsetX) = lines[i];

        // Initialize with the paragraph-wide root style
        final pb = ui.ParagraphBuilder(ui.ParagraphStyle(
          fontSize: rootStyle.fontSize,
          fontWeight: rootStyle.fontWeight,
          fontStyle: rootStyle.fontStyle,
          fontFamily: rootStyle.fontFamily ?? 'Arial',
          height: rootStyle.height,
        ));

        final int lastSeg = line.end.graphemeIndex > 0
            ? line.end.segmentIndex
            : line.end.segmentIndex - 1;

        for (int s = line.start.segmentIndex; s <= lastSeg; s++) {
          if (s >= prepared.enginePrepared.segments.length) break;

          final style = prepared.segmentStyles[s];
          final text = prepared.enginePrepared.segments[s];

          // Resolve final color including the inherited opacity context.
          final baseColor = theme.resolve(style.color);
          final effectiveColor =
              baseColor.withValues(alpha: baseColor.a * inheritedOpacity);

          // Handle partial segments at start/end
          String displayedText = text;
          if (s == line.start.segmentIndex && line.start.graphemeIndex > 0) {
            displayedText =
                text.characters.skip(line.start.graphemeIndex).string;
          }
          if (s == line.end.segmentIndex && line.end.graphemeIndex > 0) {
            final skip =
                s == line.start.segmentIndex ? line.start.graphemeIndex : 0;
            displayedText = text.characters
                .skip(skip)
                .take(line.end.graphemeIndex - skip)
                .string;
          }

          // We only need to push a style if it differs from the paragraph root
          final needsPush = style != rootStyle || effectiveColor != rootColor;

          if (needsPush) {
            pb.pushStyle(ui.TextStyle(
              color: effectiveColor,
              fontSize: style.fontSize,
              fontWeight: style.fontWeight,
              fontStyle: style.fontStyle,
              fontFamily: style.fontFamily ?? 'Arial',
            ));
          }

          pb.addText(displayedText);

          if (needsPush) {
            pb.pop();
          }
        }

        final p = pb.build()
          ..layout(const ui.ParagraphConstraints(width: double.infinity));

        paragraphs.add((p, ui.Offset(offsetX, i * lineHeight)));
      }
      return paragraphs;
    }, [lines, theme, defaultStyle, inheritedOpacity]);

    return Render(
      measure: (children) {
        double maxW = 0;
        for (final (line, offsetX) in lines) {
          if (line.width + offsetX > maxW) maxW = line.width + offsetX;
        }
        return Layout(
          size: ui.Size(maxW, totalHeight),
        );
      },
      draw: (canvas, offset, layout, theme) {
        for (final (p, lineOffset) in paragraphs) {
          canvas.drawParagraph(p, offset + lineOffset);
        }
      },
    );
  }
}
