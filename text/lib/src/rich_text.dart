import 'dart:ui' as ui;
import 'dart:math' as math;
import 'package:characters/characters.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'package:dart_pretext/dart_pretext.dart' as engine;
import 'text_engine.dart';
import 'text_span.dart';

/// A widget that renders text with multiple styles using the Pretext engine,
/// and allows child widgets to act as exclusion zones for text flow.
class RichText extends StatelessWidget {
  final TextSpan text;
  final List<Component>? children;
  final Alignment alignment;

  const RichText({
    super.key,
    required this.text,
    this.children,
    this.alignment = Alignment.topLeft,
  });

  @override
  get props => (text, children, alignment);

  @override
  Component? build() {
    final constraints = useContext(constraintsContext);
    final theme = useContext(themeContext);
    final defaultStyle = useContext(defaultTextStyleContext);
    final inheritedOpacity = useContext(opacityContext);

    // 1. Prepare the text (horizontal-only segment analysis)
    final PreparedText prepared = useMemo(() {
      final engineInstance = TextEngine();
      final rootStyle =
          theme.textTheme.bodyMedium.merge(defaultStyle).merge(text.style);
      return engineInstance.prepareRich(text, rootStyle);
    }, [text, defaultStyle, theme]);

    // 2. Persistent cache for layout and materialization results
    final cache = useResource((dispose) => _RichTextCache(), []);

    // 3. Wrap everything in a single Render pass
    return Render(
      child: Fragment(children ?? []),
      measure: (results) {
        final rootStyle =
            theme.textTheme.bodyMedium.merge(defaultStyle).merge(text.style);
        final lineHeight =
            (rootStyle.height ?? 1.2) * (rootStyle.fontSize ?? 14.0);
        final rootBaseColor = theme.resolve(rootStyle.color);
        final rootAlpha = rootBaseColor.a * inheritedOpacity;
        final rootColor = rootBaseColor.withValues(alpha: rootAlpha);

        // Check cache for hit
        if (cache.isValid(
          constraints: constraints,
          results: results,
          rootStyle: rootStyle,
          rootColor: rootColor,
          lineHeight: lineHeight,
          inheritedOpacity: inheritedOpacity,
          theme: theme,
        )) {
          return cache.layout!;
        }

        final (positionedChildren, exclusionZones) =
            _resolveExclusionZones(results, constraints);

        final lines = _steerTextLines(
          prepared.enginePrepared,
          exclusionZones,
          constraints,
          lineHeight,
        );

        final paragraphs = _materializeLines(
          prepared,
          lines,
          rootStyle,
          rootColor,
          lineHeight,
          inheritedOpacity,
          theme,
        );

        // Final size calculation
        final double maxW = _calculateMaxWidth(lines, exclusionZones);
        final double currentHeight = lines.length * lineHeight;
        final double maxChildHeight = positionedChildren.fold(
          0.0,
          (prev, res) => math.max(prev, res.offset.dy + res.size.height),
        );

        final layout = RichTextLayout(
          size: ui.Size(maxW, math.max(currentHeight, maxChildHeight)),
          children: positionedChildren,
          paragraphs: paragraphs,
        );

        // Update cache
        cache.update(
          constraints: constraints,
          results: results,
          rootStyle: rootStyle,
          rootColor: rootColor,
          lineHeight: lineHeight,
          inheritedOpacity: inheritedOpacity,
          theme: theme,
          layout: layout,
        );

        return layout;
      },
    );
  }

  (List<Layout>, List<ui.Rect>) _resolveExclusionZones(
    List<Layout> results,
    BoxConstraints constraints,
  ) {
    // First, find the "intrinsic" size or use constraints
    double maxWidth = 0;
    double maxHeight = 0;
    for (final res in results) {
      maxWidth = math.max(maxWidth, res.size.width);
      maxHeight = math.max(maxHeight, res.size.height);
    }
    final size = constraints.constrain(ui.Size(maxWidth, maxHeight));
    final positionedChildren = stackLayout(
      results,
      size,
      alignment,
    );
    final exclusionZones =
        positionedChildren.map((l) => l.offset & l.size).toList();
    return (positionedChildren, exclusionZones);
  }

  List<(engine.LayoutLine, double)> _steerTextLines(
    engine.PreparedText prepared,
    List<ui.Rect> exclusionZones,
    BoxConstraints constraints,
    double lineHeight,
  ) {
    final List<(engine.LayoutLine, double)> lines = [];
    engine.LayoutCursor cursor =
        engine.LayoutCursor(segmentIndex: 0, graphemeIndex: 0);
    double currentY = 0.0;

    while (cursor.segmentIndex < prepared.widths.length) {
      final lineTop = currentY;
      final lineBottom = currentY + lineHeight;

      double bestX = 0.0;
      double bestWidth = constraints.maxWidth;

      for (final zone in exclusionZones) {
        if (zone.bottom > lineTop && zone.top < lineBottom) {
          if (zone.left <= 0.1) {
            bestX = math.max(bestX, zone.right);
            bestWidth = math.min(bestWidth, constraints.maxWidth - bestX);
          } else if (zone.right >= constraints.maxWidth - 0.1) {
            bestWidth = math.min(bestWidth, zone.left - bestX);
          }
        }
      }

      final nLine = engine.layoutNextLine(prepared, cursor, bestWidth);
      if (nLine == null) break;

      lines.add((nLine, bestX));
      cursor = nLine.end;
      currentY += lineHeight;
    }
    return lines;
  }

  List<(ui.Paragraph, ui.Offset)> _materializeLines(
    PreparedText prepared,
    List<(engine.LayoutLine, double)> lines,
    TextStyle rootStyle,
    ui.Color rootColor,
    double lineHeight,
    double inheritedOpacity,
    ThemeData theme,
  ) {
    final List<(ui.Paragraph, ui.Offset)> paragraphs = [];
    final enginePrepared = prepared.enginePrepared;

    for (int i = 0; i < lines.length; i++) {
      final (line, offsetX) = lines[i];
      final pb = ui.ParagraphBuilder(rootStyle.toParagraphStyle());
      pb.pushStyle(rootStyle.toTextStyle(color: rootColor));

      final int lastSeg = line.end.graphemeIndex > 0
          ? line.end.segmentIndex
          : line.end.segmentIndex - 1;

      for (int s = line.start.segmentIndex; s <= lastSeg; s++) {
        if (s >= enginePrepared.segments.length) break;
        final style = prepared.segmentStyles[s];
        final textStr = enginePrepared.segments[s];

        final baseColor = theme.resolve(style.color);
        final effectiveColor =
            baseColor.withValues(alpha: baseColor.a * inheritedOpacity);

        final displayedText = _getDisplayedText(
          textStr,
          s,
          line.start,
          line.end,
        );

        final needsPush = style != rootStyle || effectiveColor != rootColor;
        if (needsPush) {
          pb.pushStyle(style.toTextStyle(color: effectiveColor));
        }
        pb.addText(displayedText);
        if (needsPush) pb.pop();
      }

      final p = pb.build()
        ..layout(const ui.ParagraphConstraints(width: double.infinity));
      paragraphs.add((p, ui.Offset(offsetX, i * lineHeight)));
    }
    return paragraphs;
  }

  String _getDisplayedText(
    String text,
    int segmentIndex,
    engine.LayoutCursor start,
    engine.LayoutCursor end,
  ) {
    String result = text;
    if (segmentIndex == start.segmentIndex && start.graphemeIndex > 0) {
      result = text.characters.skip(start.graphemeIndex).string;
    }
    if (segmentIndex == end.segmentIndex && end.graphemeIndex > 0) {
      final skip = segmentIndex == start.segmentIndex ? start.graphemeIndex : 0;
      result = text.characters.skip(skip).take(end.graphemeIndex - skip).string;
    }
    return result;
  }

  double _calculateMaxWidth(
    List<(engine.LayoutLine, double)> lines,
    List<ui.Rect> exclusionZones,
  ) {
    double maxW = 0;
    for (final (line, offsetX) in lines) {
      maxW = math.max(maxW, line.width + offsetX);
    }
    for (final zone in exclusionZones) {
      maxW = math.max(maxW, zone.right);
    }
    return maxW;
  }
}

class RichTextLayout extends Layout {
  final List<(ui.Paragraph, ui.Offset)> paragraphs;

  const RichTextLayout({
    required super.size,
    required super.children,
    required this.paragraphs,
    super.offset,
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
    for (final (p, lineOffset) in paragraphs) {
      canvas.drawParagraph(p, offset + lineOffset);
    }
  }

  @override
  RichTextLayout copyWith({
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
    return RichTextLayout(
      size: size ?? this.size,
      children: children ?? this.children,
      paragraphs: paragraphs,
      offset: offset ?? this.offset,
      data: data ?? this.data,
      transform: transform ?? this.transform,
      opacity: opacity ?? this.opacity,
      isLayer: isLayer ?? this.isLayer,
      theme: theme ?? this.theme,
    );
  }

  @override
  bool operator ==(Object other) =>
      super == other &&
      other is RichTextLayout &&
      Object.hashAll(paragraphs) == Object.hashAll(other.paragraphs);

  @override
  int get hashCode => Object.hash(super.hashCode, Object.hashAll(paragraphs));
}

class _RichTextCache {
  BoxConstraints? _constraints;
  List<Layout>? _results;
  TextStyle? _rootStyle;
  ui.Color? _rootColor;
  double? _lineHeight;
  double? _inheritedOpacity;
  ThemeData? _theme;

  Layout? layout;

  bool isValid({
    required BoxConstraints constraints,
    required List<Layout> results,
    required TextStyle rootStyle,
    required ui.Color rootColor,
    required double lineHeight,
    required double inheritedOpacity,
    required ThemeData theme,
  }) {
    if (layout == null) return false;
    if (_constraints != constraints) return false;
    if (_rootStyle != rootStyle) return false;
    if (_rootColor != rootColor) return false;
    if (_lineHeight != lineHeight) return false;
    if (_inheritedOpacity != inheritedOpacity) return false;
    if (_theme != theme) return false;

    // Check results list
    if (_results == null || _results!.length != results.length) return false;
    for (int i = 0; i < results.length; i++) {
      final a = _results![i];
      final b = results[i];
      if (a != b) {
        return false;
      }
    }

    return true;
  }

  void update({
    required BoxConstraints constraints,
    required List<Layout> results,
    required TextStyle rootStyle,
    required ui.Color rootColor,
    required double lineHeight,
    required double inheritedOpacity,
    required ThemeData theme,
    required Layout layout,
  }) {
    _constraints = constraints;
    _results = List.from(results); // Shallow copy
    _rootStyle = rootStyle;
    _rootColor = rootColor;
    _lineHeight = lineHeight;
    _inheritedOpacity = inheritedOpacity;
    _theme = theme;
    this.layout = layout;
  }
}
