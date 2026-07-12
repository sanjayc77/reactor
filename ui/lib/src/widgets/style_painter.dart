import 'dart:ui';
import 'package:reactor_ui/reactor_ui.dart';

/// A generic default [Painter] that styles standard box/container visual
/// attributes (fill color, border, border radius, and box shadows).
///
/// This avoids the need to write custom [Painter] subclasses for basic
/// component styling.
class StylePainter extends Painter {
  final Color? color;
  final Border? border;
  final double? borderRadius;
  final List<BoxShadow>? boxShadow;

  /// Lazily cached painter, constructed on first [draw] call.
  DecoratedPainter? _cachedPainter;

  StylePainter({this.color, this.border, this.borderRadius, this.boxShadow});

  @override
  get props => (color, border, borderRadius, boxShadow);

  @override
  void draw(PaintContext ctx, Offset offset, Layout layout) {
    (_cachedPainter ??= DecoratedPainter(
      BoxDecoration(
        color: color,
        border: border,
        borderRadius: borderRadius != null
            ? BorderRadius.all(borderRadius!)
            : null,
        boxShadow: boxShadow,
      ),
    )).draw(ctx, offset, layout);
  }
}
