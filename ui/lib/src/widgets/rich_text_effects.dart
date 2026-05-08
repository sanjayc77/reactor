import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import 'package:dart_pretext/dart_pretext.dart' as engine;

/// Result of a line steering operation.
class LineSteering {
  final double maxWidth;
  final double offsetX;

  LineSteering({required this.maxWidth, this.offsetX = 0.0});
}

/// Base class for all RichText typographic effects.
abstract class RichTextEffect {
  const RichTextEffect();

  /// Allows the effect to modify the width and horizontal offset of a line.
  LineSteering? steer(
    int lineIndex,
    engine.LayoutCursor currentCursor,
    BoxConstraints constraints,
  );
}

/// An effect that reserves a rectangular space for a drop cap.
class DropCapEffect extends RichTextEffect {
  final double width;
  final double height;
  final int lines;
  final double padding;
  final ui.TextAlign alignment;

  const DropCapEffect({
    required this.width,
    required this.height,
    this.lines = 3,
    this.padding = 0.0,
    this.alignment = ui.TextAlign.left,
  });

  @override
  LineSteering? steer(
    int lineIndex,
    engine.LayoutCursor currentCursor,
    BoxConstraints constraints,
  ) {
    if (lineIndex < lines) {
      final totalWidth = width + padding;
      if (alignment == ui.TextAlign.right) {
        return LineSteering(
          maxWidth: constraints.maxWidth - totalWidth,
          offsetX: 0.0,
        );
      } else {
        return LineSteering(
          maxWidth: constraints.maxWidth - totalWidth,
          offsetX: totalWidth,
        );
      }
    }
    return null;
  }
}

/// An effect that flows text around an irregular path.
class ExclusionZoneEffect extends RichTextEffect {
  final ui.Path path;
  final double lineHeight;

  const ExclusionZoneEffect({
    required this.path,
    required this.lineHeight,
  });

  @override
  LineSteering? steer(
    int lineIndex,
    engine.LayoutCursor currentCursor,
    BoxConstraints constraints,
  ) {
    final top = lineIndex * lineHeight;
    final bottom = (lineIndex + 1) * lineHeight;
    final middle = (top + bottom) / 2.0;

    final bounds = path.getBounds();
    if (middle >= bounds.top && middle <= bounds.bottom) {
      if (bounds.left < constraints.maxWidth / 2) {
        return LineSteering(
          maxWidth: constraints.maxWidth - bounds.right,
          offsetX: bounds.right,
        );
      }
    }
    
    return null;
  }
}
