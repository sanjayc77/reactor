import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import 'package:dart_pretext/dart_pretext.dart' as engine;

/// A function that measures the width of a single-line string.
typedef MeasureFunc = double Function(String text, TextStyle style);

/// A container that pairs Pretext layout data with Reactor style metadata.
class PreparedText {
  final engine.PreparedText enginePrepared;
  final List<TextStyle> segmentStyles;

  PreparedText(this.enginePrepared, this.segmentStyles);
}

/// The core engine handle for text layout in Reactor.
class TextEngine {
  final MeasureFunc measure;

  TextEngine([this.measure = _measure]);

  /// Prepares a multi-style span tree for layout.
  PreparedText prepareRich(TextSpan root, TextStyle rootStyle) {
    final fragments = root.flatten(rootStyle);
    final List<String> segments = [];
    final List<double> widths = [];
    final List<engine.SegmentBreakKind> kinds = [];
    final List<List<double>?> breakableWidths = [];
    final List<List<double>?> breakablePrefixWidths = [];
    final List<TextStyle> segmentStyles = [];

    for (final fragment in fragments) {
      final font = _Font(fragment.style, measure);
      final prepared = engine.prepare(fragment.text, font);

      for (int i = 0; i < prepared.segments.length; i++) {
        segments.add(prepared.segments[i]);
        widths.add(prepared.widths[i]);
        kinds.add(fragment.atomic
            ? engine.SegmentBreakKind.text
            : prepared.kinds[i]);
        breakableWidths.add(prepared.breakableWidths[i]);
        breakablePrefixWidths.add(prepared.breakablePrefixWidths[i]);
        segmentStyles.add(fragment.style);
      }
    }

    return PreparedText(
      engine.PreparedText(
        segments: segments,
        widths: widths,
        kinds: kinds,
        breakableWidths: breakableWidths,
        breakablePrefixWidths: breakablePrefixWidths,
      ),
      segmentStyles,
    );
  }
}

class _Font extends engine.Font {
  final TextStyle style;
  final MeasureFunc measure;

  _Font(this.style, this.measure);

  @override
  double measureWidth(String text) => measure(text, style);
}

double _measure(String text, TextStyle style) {
  final pb = ui.ParagraphBuilder(ui.ParagraphStyle(
    fontSize: style.fontSize,
    fontWeight: style.fontWeight,
    fontStyle: style.fontStyle,
    fontFamily: style.fontFamily ?? 'Arial',
  ))
    ..pushStyle(ui.TextStyle(
      fontSize: style.fontSize,
      fontWeight: style.fontWeight,
      fontStyle: style.fontStyle,
      fontFamily: style.fontFamily ?? 'Arial',
    ))
    ..addText(text);
  final p = pb.build()
    ..layout(const ui.ParagraphConstraints(width: double.infinity));
  return p.maxIntrinsicWidth;
}
