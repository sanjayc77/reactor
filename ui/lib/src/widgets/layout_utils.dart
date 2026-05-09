import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';

/// Helper to resolve positioning for children that may have [StackLayoutData].
List<Layout> stackLayout(
  List<Layout> results,
  ui.Size size,
  Alignment alignment,
) {
  final List<Layout> positionedChildren = [];

  for (final res in results) {
    final data = res.data;
    double? x, y;
    double width = res.size.width;
    double height = res.size.height;

    if (data is StackLayoutData) {
      x = data.left;
      y = data.top;
      if (data.width != null) width = data.width!;
      if (data.height != null) height = data.height!;

      if (x == null && data.right != null) {
        x = size.width - width - data.right!;
      }
      if (y == null && data.bottom != null) {
        y = size.height - height - data.bottom!;
      }

      // Alignment fallback
      final remaining = ui.Size(size.width - width, size.height - height);
      x ??= alignment.resolve(remaining).dx;
      y ??= alignment.resolve(remaining).dy;
    } else {
      final offset = alignment.resolve(
        ui.Size(size.width - width, size.height - height),
      );
      x = offset.dx;
      y = offset.dy;
    }

    positionedChildren.add(
      res.copyWith(
        offset: ui.Offset(x, y),
        size: ui.Size(width, height),
      ),
    );
  }

  return positionedChildren;
}
