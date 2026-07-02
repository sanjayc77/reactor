import 'dart:ui' as ui;
import 'dart:isolate';
import 'dart:async';
import 'package:reactor_ui/reactor_ui.dart';
import 'package:dart_pretext/dart_pretext.dart' as engine;
import 'text_span.dart';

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
      final count = prepared.segments.length;

      segments.addAll(prepared.segments);
      widths.addAll(prepared.widths);
      breakableWidths.addAll(prepared.breakableWidths);
      breakablePrefixWidths.addAll(prepared.breakablePrefixWidths);

      // Batch fill metadata that repeats per fragment
      segmentStyles.addAll(List.filled(count, fragment.style));

      if (fragment.atomic) {
        kinds.addAll(List.filled(count, engine.SegmentBreakKind.text));
      } else {
        kinds.addAll(prepared.kinds);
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

  /// Prepares a multi-style span tree asynchronously using a background isolate
  /// and a one-way recorded measurements approach.
  static Future<PreparedText> prepareRichAsync(
    TextSpan root,
    TextStyle rootStyle, [
    MeasureFunc measure = _measure,
  ]) async {
    final List<TextStyle> styleRegistry = [];
    final fragments = root.flattenSerialized(rootStyle, styleRegistry);

    // 1. Coarse recording pass to find all unique segment/style pairs to measure.
    final Set<(String, int)> uniquePairs = {};
    for (final fragment in fragments) {
      final recordingFont = _RecordingFont();
      engine.prepare(fragment.text, recordingFont);

      final styleId = fragment.styleId;
      for (final seg in recordingFont.segments) {
        uniquePairs.add((seg, styleId));
      }
    }

    // 2. Measure all cache misses on the main thread.
    final Map<(String, int), double> resolvedWidths = {};
    int missCount = 0;
    for (final pair in uniquePairs) {
      final text = pair.$1;
      final styleId = pair.$2;
      final style = styleRegistry[styleId];

      final cacheKey = (text, style);
      if (!_mainThreadSegmentCache.containsKey(cacheKey)) {
        resolvedWidths[pair] = measure(text, style);
        missCount++;
        // Yield every 50 cache misses (approx 1ms of work) to keep the UI responsive
        if (missCount % 50 == 0) {
          await null; // Yield to event loop
        }
      } else {
        resolvedWidths[pair] = _mainThreadSegmentCache[cacheKey]!;
      }
    }

    // 3. Spawn isolate to perform the final data structure compilation.
    final completer = Completer<PreparedText>();
    final responsePort = ReceivePort();

    Isolate? isolate;

    responsePort.listen((message) {
      if (message is _IsolateResponse) {
        final List<TextStyle> segmentStyles = message.styleIds
            .map((id) => styleRegistry[id])
            .toList();

        final prepared = PreparedText(
          engine.PreparedText(
            segments: message.segments,
            widths: message.widths,
            kinds: message.kinds,
            breakableWidths: message.breakableWidths,
            breakablePrefixWidths: message.breakablePrefixWidths,
          ),
          segmentStyles,
        );

        completer.complete(prepared);
        responsePort.close();
        isolate?.kill();
      }
    });

    isolate = await Isolate.spawn(
      _prepareIsolateEntryPoint,
      _IsolateInput(responsePort.sendPort, fragments, resolvedWidths),
    );

    return completer.future;
  }
}

class _Font extends engine.Font {
  final TextStyle style;
  final MeasureFunc measure;

  _Font(this.style, this.measure);

  @override
  double measureWidth(String text) => measure(text, style);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _Font && style == other.style && measure == other.measure;

  @override
  int get hashCode => Object.hash(style, measure);
}

final Map<(String, TextStyle), double> _mainThreadSegmentCache = {};

double _measure(String text, TextStyle style) {
  final key = (text, style);
  var width = _mainThreadSegmentCache[key];
  if (width == null) {
    final pb = ui.ParagraphBuilder(style.toParagraphStyle())..addText(text);
    final p = pb.build()
      ..layout(const ui.ParagraphConstraints(width: double.infinity));
    width = p.maxIntrinsicWidth;
    _mainThreadSegmentCache[key] = width;
  }
  return width;
}

class _RecordingFont extends engine.Font {
  final List<String> segments = [];

  @override
  double measureWidth(String seg) {
    segments.add(seg);
    return 0.0;
  }
}

class _IsolateInput {
  final SendPort replyPort;
  final List<SerializedTextFragment> fragments;
  final Map<(String, int), double> resolvedWidths;

  _IsolateInput(this.replyPort, this.fragments, this.resolvedWidths);
}

class _IsolateResponse {
  final List<String> segments;
  final List<double> widths;
  final List<engine.SegmentBreakKind> kinds;
  final List<List<double>?> breakableWidths;
  final List<List<double>?> breakablePrefixWidths;
  final List<int> styleIds;

  _IsolateResponse({
    required this.segments,
    required this.widths,
    required this.kinds,
    required this.breakableWidths,
    required this.breakablePrefixWidths,
    required this.styleIds,
  });
}

class _ResolvedFont extends engine.Font {
  final int styleId;
  final Map<(String, int), double> resolvedWidths;

  _ResolvedFont(this.styleId, this.resolvedWidths);

  @override
  double measureWidth(String seg) {
    return resolvedWidths[(seg, styleId)] ?? 0.0;
  }
}

void _prepareIsolateEntryPoint(_IsolateInput input) {
  final replyPort = input.replyPort;
  final fragments = input.fragments;
  final resolvedWidths = input.resolvedWidths;

  final List<String> segmentsList = [];
  final List<double> widthsList = [];
  final List<engine.SegmentBreakKind> kindsList = [];
  final List<List<double>?> breakableWidthsList = [];
  final List<List<double>?> breakablePrefixWidthsList = [];
  final List<int> styleIdsList = [];

  for (int f = 0; f < fragments.length; f++) {
    final fragment = fragments[f];
    final font = _ResolvedFont(fragment.styleId, resolvedWidths);
    final prepared = engine.prepare(fragment.text, font);
    final count = prepared.segments.length;

    segmentsList.addAll(prepared.segments);
    widthsList.addAll(prepared.widths);
    breakableWidthsList.addAll(prepared.breakableWidths);
    breakablePrefixWidthsList.addAll(prepared.breakablePrefixWidths);

    if (fragment.atomic) {
      kindsList.addAll(List.filled(count, engine.SegmentBreakKind.text));
    } else {
      kindsList.addAll(prepared.kinds);
    }

    styleIdsList.addAll(List.filled(count, fragment.styleId));
  }

  replyPort.send(_IsolateResponse(
    segments: segmentsList,
    widths: widthsList,
    kinds: kindsList,
    breakableWidths: breakableWidthsList,
    breakablePrefixWidths: breakablePrefixWidthsList,
    styleIds: styleIdsList,
  ));
}
