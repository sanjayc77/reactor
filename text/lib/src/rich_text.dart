import 'dart:ui' as ui;
import 'dart:math' as math;
import 'package:characters/characters.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'package:dart_pretext/dart_pretext.dart' as engine;
import 'text_engine.dart';
import 'text_span.dart';

/// A hook that asynchronously prepares a [TextSpan] using a background isolate
/// and returns the [PreparedText] result when complete.
PreparedText? usePreparedText(TextSpan text, TextStyle style) {
  final state = useState<PreparedText?>(null);

  useEffect(() {
    var isCancelled = false;
    state.$2(null);

    TextEngine.prepareRichAsync(text, style).then((prepared) {
      if (!isCancelled) {
        state.$2(prepared);
      }
    });

    return () {
      isCancelled = true;
    };
  }, [text, style]);

  return state.$1;
}

/// A widget that renders text with multiple styles using the Pretext engine,
/// and allows child widgets to act as exclusion zones for text flow.
class RichText extends StatelessWidget {
  final TextSpan? text;
  final PreparedText? prepared;
  final List<Component>? children;
  final Alignment alignment;
  final bool sync;
  final int startLine;
  final int? maxLines;
  final int columns;
  final double columnGap;
  final double? columnHeight;
  final ui.Path? shape;
  final bool shrinkWrap;

  const RichText({
    super.key,
    this.text,
    this.prepared,
    this.children,
    this.alignment = Alignment.topLeft,
    this.sync = false,
    this.startLine = 0,
    this.maxLines,
    this.columns = 1,
    this.columnGap = 16.0,
    this.columnHeight,
    this.shape,
    this.shrinkWrap = false,
  }) : assert(text != null || prepared != null,
            'Either text or prepared must be provided');

  @override
  get props => (
        text,
        prepared,
        children,
        alignment,
        sync,
        startLine,
        maxLines,
        columns,
        columnGap,
        columnHeight,
        shape,
        shrinkWrap
      );

  @override
  Component? build() {
    final theme = useContext(themeContext);
    final defaultStyle = useContext(defaultTextStyleContext);
    final inheritedOpacity = useContext(opacityContext);

    final rootStyle =
        theme.textTheme.bodyMedium.merge(defaultStyle).merge(text?.style);

    final bool prepareSynchronously =
        sync || prepared != null || (text != null && text!.textLength < 1000);

    final PreparedText? resolvedPrepared;
    if (prepareSynchronously) {
      resolvedPrepared = useMemo(() {
        if (prepared != null) return prepared!;
        final engineInstance = TextEngine();
        return engineInstance.prepareRich(text!, rootStyle);
      }, [text, prepared, rootStyle]);
    } else {
      resolvedPrepared = usePreparedText(text!, rootStyle);
    }

    if (resolvedPrepared == null) {
      return const SizedBox();
    }

    // Persistent cache for layout and materialization results
    final cache = useResource((dispose) => _RichTextCache(), []);

    // Wrap everything in a single Render pass
    return Render(
      child: Fragment(children ?? []),
      delegate: RichTextLayoutDelegate(
        alignment: alignment,
        prepared: resolvedPrepared,
        cache: cache,
        rootStyle: rootStyle,
        inheritedOpacity: inheritedOpacity,
        theme: theme,
        startLine: startLine,
        maxLines: maxLines,
        columns: columns,
        columnGap: columnGap,
        columnHeight: columnHeight,
        shape: shape,
        shrinkWrap: shrinkWrap,
      ),
    );
  }
}

class RichTextLayoutDelegate extends LayoutDelegate {
  final Alignment alignment;
  final PreparedText prepared;
  final _RichTextCache cache;
  final TextStyle rootStyle;
  final double inheritedOpacity;
  final ThemeData theme;
  final int startLine;
  final int? maxLines;
  final int columns;
  final double columnGap;
  final double? columnHeight;
  final ui.Path? shape;
  final bool shrinkWrap;

  const RichTextLayoutDelegate({
    required this.alignment,
    required this.prepared,
    required this.cache,
    required this.rootStyle,
    required this.inheritedOpacity,
    required this.theme,
    required this.startLine,
    required this.maxLines,
    required this.columns,
    required this.columnGap,
    required this.columnHeight,
    required this.shape,
    required this.shrinkWrap,
  });

  @override
  get props => (
        alignment,
        prepared,
        cache,
        rootStyle,
        inheritedOpacity,
        theme,
        startLine,
        maxLines,
        columns,
        columnGap,
        columnHeight,
        shape,
        shrinkWrap,
      );

  @override
  Layout performLayout(BoxConstraints constraints, List<Layout> children) {
    final lineHeight = (rootStyle.height ?? 1.2) * (rootStyle.fontSize ?? 14.0);
    final rootBaseColor = theme.resolve(rootStyle.color);
    final rootAlpha = rootBaseColor.a * inheritedOpacity;
    final rootColor = rootBaseColor.withValues(alpha: rootAlpha);

    // Check cache for hit
    if (cache.isValid(
      constraints: constraints,
      results: children,
      rootStyle: rootStyle,
      rootColor: rootColor,
      lineHeight: lineHeight,
      inheritedOpacity: inheritedOpacity,
      theme: theme,
      startLine: startLine,
      maxLines: maxLines,
      columns: columns,
      columnGap: columnGap,
      columnHeight: columnHeight,
      shape: shape,
      shrinkWrap: shrinkWrap,
    )) {
      return cache.layout!;
    }

    final (positionedChildren, _) =
        _resolveExclusionZones(children, constraints);

    // Speculative shrinkwrap width solver
    double targetWidth = constraints.maxWidth;
    if (shrinkWrap) {
      final initialLines = _steerTextLines(
        prepared.enginePrepared,
        positionedChildren,
        constraints,
        lineHeight,
        constraints.maxWidth,
      );
      final int targetCount = initialLines.length;

      double low = 0.0;
      double high = constraints.maxWidth;
      for (int step = 0; step < 10; step++) {
        final mid = (low + high) / 2;
        final testLines = _steerTextLines(
          prepared.enginePrepared,
          positionedChildren,
          constraints,
          lineHeight,
          mid,
        );
        if (testLines.length <= targetCount) {
          high = mid;
        } else {
          low = mid;
        }
      }
      targetWidth = high;
    }

    final lines = _steerTextLines(
      prepared.enginePrepared,
      positionedChildren,
      constraints,
      lineHeight,
      targetWidth,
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
    final double maxW = _calculateMaxWidth(lines, positionedChildren);
    final double maxLineHeight = lines.isEmpty
        ? 0.0
        : lines.fold(
            0.0, (prev, line) => math.max(prev, line.$2.dy + lineHeight));
    final double maxChildHeight = positionedChildren.fold(
      0.0,
      (prev, res) => math.max(prev, res.offset.dy + res.size.height),
    );
    final double finalH = math.max(maxLineHeight, maxChildHeight);
    final double layoutW = shrinkWrap
        ? maxW
        : (constraints.maxWidth.isFinite ? constraints.maxWidth : maxW);

    final layout = Layout(
      size: ui.Size(layoutW, finalH),
      children: positionedChildren,
      painter: RichTextPainter(paragraphs),
    );

    // Update cache
    cache.update(
      constraints: constraints,
      results: children,
      rootStyle: rootStyle,
      rootColor: rootColor,
      lineHeight: lineHeight,
      inheritedOpacity: inheritedOpacity,
      theme: theme,
      layout: layout,
      startLine: startLine,
      maxLines: maxLines,
      columns: columns,
      columnGap: columnGap,
      columnHeight: columnHeight,
      shape: shape,
      shrinkWrap: shrinkWrap,
    );

    return layout;
  }

  (List<Layout>, List<ui.Rect>) _resolveExclusionZones(
    List<Layout> results,
    BoxConstraints constraints,
  ) {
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

  List<(engine.LayoutLine, ui.Offset, bool, double)> _steerTextLines(
    engine.PreparedText prepared,
    List<Layout> positionedChildren,
    BoxConstraints constraints,
    double lineHeight,
    double totalWidth,
  ) {
    final List<(engine.LayoutLine, ui.Offset, bool, double)> lines = [];
    engine.LayoutCursor cursor =
        engine.LayoutCursor(segmentIndex: 0, graphemeIndex: 0);

    final double colWidth =
        (totalWidth - (columnGap * (columns - 1))) / columns;
    final double colHeight = columnHeight ??
        (constraints.maxHeight != double.infinity
            ? constraints.maxHeight
            : double.infinity);

    // 1. Fast arithmetic walk up to startLine
    for (int i = 0; i < startLine; i++) {
      if (cursor.segmentIndex >= prepared.widths.length) break;
      final nLine = engine.layoutNextLine(prepared, cursor, colWidth);
      if (nLine == null) break;
      cursor = nLine.end;
    }

    double currentY = 0.0;
    int currentColumn = 0;
    int lineCount = 0;

    // 2. Layout and materialize only the visible slice up to maxLines
    while (cursor.segmentIndex < prepared.widths.length) {
      if (maxLines != null && lineCount >= maxLines!) {
        break;
      }

      // If columns > 1, check if vertical space is exhausted in current column
      if (columns > 1 && currentY + lineHeight > colHeight) {
        currentColumn++;
        currentY = 0.0;
        if (currentColumn >= columns) {
          break; // All columns filled
        }
      }

      final double columnLeft =
          currentColumn == 0 ? 0.0 : currentColumn * (colWidth + columnGap);
      final double columnRight =
          columns == 1 ? totalWidth : columnLeft + colWidth;

      final double lineTop = currentY;
      final double lineBottom = currentY + lineHeight;
      final double yMid = lineTop + lineHeight / 2.0;

      double bestLeft = columnLeft;
      double bestRight = columnRight;

      // Apply shape inclusion if shape is provided
      if (shape != null) {
        final shapeTop = cache.scanlineCache
            .getInterval(shape!, lineTop, columnLeft, columnRight);
        final shapeMid = cache.scanlineCache
            .getInterval(shape!, yMid, columnLeft, columnRight);
        final shapeBottom = cache.scanlineCache
            .getInterval(shape!, lineBottom, columnLeft, columnRight);

        if (shapeTop == null || shapeMid == null || shapeBottom == null) {
          // If any part of the line height is outside the shape, skip this line
          currentY += lineHeight;
          lineCount++;
          continue;
        }

        bestLeft = math.max(shapeTop.$1, math.max(shapeMid.$1, shapeBottom.$1));
        bestRight =
            math.min(shapeTop.$2, math.min(shapeMid.$2, shapeBottom.$2));
        if (bestLeft >= bestRight) {
          currentY += lineHeight;
          lineCount++;
          continue;
        }
      }

      // Apply child exclusion zones
      for (final child in positionedChildren) {
        final childRect = child.offset & child.size;
        // Check if there is vertical overlap
        if (childRect.bottom > lineTop && childRect.top < lineBottom) {
          // Check if there is horizontal overlap with current column boundaries
          if (childRect.left < columnRight && childRect.right > columnLeft) {
            double exStart = childRect.left;
            double exEnd = childRect.right;

            // If the child layout has a custom shape, query its interval at lineTop, yMid, lineBottom
            if (child.shape != null) {
              final yLocalTop = lineTop - child.offset.dy;
              final yLocalMid = yMid - child.offset.dy;
              final yLocalBottom = lineBottom - child.offset.dy;

              final intervalTop = cache.scanlineCache
                  .getInterval(child.shape!, yLocalTop, 0.0, child.size.width);
              final intervalMid = cache.scanlineCache
                  .getInterval(child.shape!, yLocalMid, 0.0, child.size.width);
              final intervalBottom = cache.scanlineCache.getInterval(
                  child.shape!, yLocalBottom, 0.0, child.size.width);

              double? minS;
              double? maxE;
              if (intervalTop != null) {
                minS = intervalTop.$1;
                maxE = intervalTop.$2;
              }
              if (intervalMid != null) {
                minS = minS == null
                    ? intervalMid.$1
                    : math.min(minS, intervalMid.$1);
                maxE = maxE == null
                    ? intervalMid.$2
                    : math.max(maxE, intervalMid.$2);
              }
              if (intervalBottom != null) {
                minS = minS == null
                    ? intervalBottom.$1
                    : math.min(minS, intervalBottom.$1);
                maxE = maxE == null
                    ? intervalBottom.$2
                    : math.max(maxE, intervalBottom.$2);
              }

              if (minS != null && maxE != null) {
                exStart = minS + child.offset.dx;
                exEnd = maxE + child.offset.dx;
              } else {
                // If the shape has no overlap at this line, skip exclusion for this child
                continue;
              }
            }

            // Exclude the horizontal interval [exStart, exEnd] from [bestLeft, bestRight]
            if (exStart < bestRight && exEnd > bestLeft) {
              if (exStart <= bestLeft + 0.1) {
                bestLeft = math.max(bestLeft, exEnd);
              } else if (exEnd >= bestRight - 0.1) {
                bestRight = math.min(bestRight, exStart);
              } else {
                // Middle exclusion: choose the wider remaining gap
                if (exStart - bestLeft > bestRight - exEnd) {
                  bestRight = exStart;
                } else {
                  bestLeft = exEnd;
                }
              }
            }
          }
        }
      }

      final double bestWidth = math.max(0.0, bestRight - bestLeft);
      final nLine = engine.layoutNextLine(prepared, cursor, bestWidth);
      if (nLine == null) break;

      final bool isClear =
          (bestLeft == columnLeft) && (bestRight == columnRight);
      lines.add((nLine, ui.Offset(bestLeft, currentY), isClear, colWidth));
      cursor = nLine.end;
      currentY += lineHeight;
      lineCount++;
    }

    return lines;
  }

  List<(ui.Paragraph, ui.Offset)> _materializeLines(
    PreparedText prepared,
    List<(engine.LayoutLine, ui.Offset, bool, double)> lines,
    TextStyle rootStyle,
    ui.Color rootColor,
    double lineHeight,
    double inheritedOpacity,
    ThemeData theme,
  ) {
    final List<(ui.Paragraph, ui.Offset)> paragraphs = [];
    final enginePrepared = prepared.enginePrepared;

    int i = 0;
    while (i < lines.length) {
      final (line, offset, isClear, width) = lines[i];

      if (isClear) {
        // Find how many consecutive clear lines have the same offset.dx (same column) and same width
        int count = 1;
        while (i + count < lines.length) {
          final nextLine = lines[i + count];
          if (nextLine.$3 &&
              nextLine.$2.dx == offset.dx &&
              nextLine.$4 == width) {
            count++;
          } else {
            break;
          }
        }

        if (count > 1) {
          final pb = ui.ParagraphBuilder(rootStyle.toParagraphStyle());
          pb.pushStyle(rootStyle.toTextStyle(color: rootColor));

          for (int lineIdx = 0; lineIdx < count; lineIdx++) {
            final currentLine = lines[i + lineIdx].$1;
            final int lastSeg = currentLine.end.graphemeIndex > 0
                ? currentLine.end.segmentIndex
                : currentLine.end.segmentIndex - 1;

            for (int s = currentLine.start.segmentIndex; s <= lastSeg; s++) {
              if (s >= enginePrepared.segments.length) break;
              final style = prepared.segmentStyles[s];
              final textStr = enginePrepared.segments[s];

              final baseColor = theme.resolve(style.color);
              final effectiveColor =
                  baseColor.withValues(alpha: baseColor.a * inheritedOpacity);

              final displayedText = _getDisplayedText(
                textStr,
                s,
                currentLine.start,
                currentLine.end,
              );

              final needsPush =
                  style != rootStyle || effectiveColor != rootColor;
              if (needsPush) {
                pb.pushStyle(style.toTextStyle(color: effectiveColor));
              }
              pb.addText(displayedText);
              if (needsPush) pb.pop();
            }

            if (lineIdx < count - 1) {
              pb.addText('\n');
            }
          }

          final p = pb.build()
            ..layout(const ui.ParagraphConstraints(width: double.infinity));
          paragraphs.add((p, offset));

          i += count;
          continue;
        }
      }

      // Single line fallback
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
        ..layout(
            ui.ParagraphConstraints(width: isClear ? width : double.infinity));
      paragraphs.add((p, offset));
      i++;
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
    List<(engine.LayoutLine, ui.Offset, bool, double)> lines,
    List<Layout> children,
  ) {
    double maxW = 0;
    for (final (line, offset, _, _) in lines) {
      maxW = math.max(maxW, line.width + offset.dx);
    }
    for (final child in children) {
      maxW = math.max(maxW, child.offset.dx + child.size.width);
    }
    return maxW;
  }
}

class PathScanlineCache {
  final Map<ui.Path, Map<(int, int, int), (double, double)?>> _cache = {};
  final Map<ui.Path, List<List<ui.Offset>>> _pathContours = {};

  (double, double)? getInterval(
    ui.Path path,
    double yLocal,
    double minX,
    double maxX,
  ) {
    final keyY = (yLocal * 10).round();
    final key = (keyY, minX.round(), maxX.round());
    final pathCache = _cache.putIfAbsent(path, () => {});
    if (pathCache.containsKey(key)) {
      return pathCache[key];
    }

    final result = _computeIntervalAnalytic(path, yLocal, minX, maxX);
    pathCache[key] = result;
    return result;
  }

  List<List<ui.Offset>> _getOrFlattenPath(ui.Path path) {
    return _pathContours.putIfAbsent(path, () {
      final List<List<ui.Offset>> contours = [];
      final ui.PathMetrics metrics = path.computeMetrics();
      for (final ui.PathMetric metric in metrics) {
        final List<ui.Offset> vertices = [];
        double distance = 0.0;
        while (distance < metric.length) {
          final tangent = metric.getTangentForOffset(distance);
          if (tangent != null) {
            vertices.add(tangent.position);
          }
          distance += 4.0; // 4px spacing for high-precision boundaries
        }
        final endTangent = metric.getTangentForOffset(metric.length);
        if (endTangent != null) {
          vertices.add(endTangent.position);
        }
        if (vertices.isNotEmpty) {
          contours.add(vertices);
        }
      }
      return contours;
    });
  }

  (double, double)? _computeIntervalAnalytic(
    ui.Path path,
    double yLocal,
    double minX,
    double maxX,
  ) {
    final contours = _getOrFlattenPath(path);
    if (contours.isEmpty) return null;

    double? bestMin;
    double? bestMax;

    for (final contour in contours) {
      final count = contour.length;
      if (count < 2) continue;
      for (int i = 0; i < count; i++) {
        final p1 = contour[i];
        final p2 = contour[(i + 1) % count];

        // Check if edge crosses the horizontal line
        if ((p1.dy <= yLocal && p2.dy > yLocal) ||
            (p2.dy <= yLocal && p1.dy > yLocal)) {
          final double t = (yLocal - p1.dy) / (p2.dy - p1.dy);
          final double intersectX = p1.dx + t * (p2.dx - p1.dx);

          // Constrain intersection to [minX, maxX]
          if (intersectX >= minX && intersectX <= maxX) {
            bestMin =
                bestMin == null ? intersectX : math.min(bestMin, intersectX);
            bestMax =
                bestMax == null ? intersectX : math.max(bestMax, intersectX);
          }
        }
      }
    }

    if (bestMin == null || bestMax == null || bestMin >= bestMax) {
      return null;
    }
    return (bestMin, bestMax);
  }
}

class RichTextPainter extends Painter {
  final List<(ui.Paragraph, ui.Offset)> paragraphs;

  const RichTextPainter(this.paragraphs);

  @override
  get props => (paragraphs,);

  @override
  void draw(PaintContext ctx, ui.Offset offset, Layout layout) {
    final canvas = ctx.canvas;
    for (final (p, lineOffset) in paragraphs) {
      canvas.drawParagraph(p, offset + lineOffset);
    }
  }
}

class _RichTextCache {
  BoxConstraints? _constraints;
  List<Layout>? _results;
  TextStyle? _rootStyle;
  ui.Color? _rootColor;
  double? _lineHeight;
  double? _inheritedOpacity;
  ThemeData? _theme;
  int? _startLine;
  int? _maxLines;
  int? _columns;
  double? _columnGap;
  double? _columnHeight;
  ui.Path? _shape;
  bool? _shrinkWrap;

  final PathScanlineCache scanlineCache = PathScanlineCache();
  Layout? layout;

  bool isValid({
    required BoxConstraints constraints,
    required List<Layout> results,
    required TextStyle rootStyle,
    required ui.Color rootColor,
    required double lineHeight,
    required double inheritedOpacity,
    required ThemeData theme,
    required int startLine,
    required int? maxLines,
    required int columns,
    required double columnGap,
    required double? columnHeight,
    required ui.Path? shape,
    required bool shrinkWrap,
  }) {
    if (layout == null) return false;
    if (_constraints != constraints) return false;
    if (_rootStyle != rootStyle) return false;
    if (_rootColor != rootColor) return false;
    if (_lineHeight != lineHeight) return false;
    if (_inheritedOpacity != inheritedOpacity) return false;
    if (_theme != theme) return false;
    if (_startLine != startLine) return false;
    if (_maxLines != maxLines) return false;
    if (_columns != columns) return false;
    if (_columnGap != columnGap) return false;
    if (_columnHeight != columnHeight) return false;
    if (_shape != shape) return false;
    if (_shrinkWrap != shrinkWrap) return false;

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
    required int startLine,
    required int? maxLines,
    required int columns,
    required double columnGap,
    required double? columnHeight,
    required ui.Path? shape,
    required bool shrinkWrap,
  }) {
    _constraints = constraints;
    _results = List.from(results); // Shallow copy
    _rootStyle = rootStyle;
    _rootColor = rootColor;
    _lineHeight = lineHeight;
    _inheritedOpacity = inheritedOpacity;
    _theme = theme;
    this.layout = layout;
    _startLine = startLine;
    _maxLines = maxLines;
    _columns = columns;
    _columnGap = columnGap;
    _columnHeight = columnHeight;
    _shape = shape;
    _shrinkWrap = shrinkWrap;
  }
}
