import 'dart:ui';

import 'package:reactor_ui/reactor_ui.dart';

enum Axis { horizontal, vertical }

enum MainAxisAlignment {
  start,
  end,
  center,
  spaceBetween,
  spaceAround,
  spaceEvenly,
}

enum CrossAxisAlignment {
  start,
  end,
  center,
  stretch,
}

/// Constraints for box layout.
class BoxConstraints {
  final double minWidth;
  final double maxWidth;
  final double minHeight;
  final double maxHeight;

  const BoxConstraints({
    this.minWidth = 0.0,
    this.maxWidth = double.infinity,
    this.minHeight = 0.0,
    this.maxHeight = double.infinity,
  });

  BoxConstraints.tight(Size size)
      : minWidth = size.width,
        maxWidth = size.width,
        minHeight = size.height,
        maxHeight = size.height;

  Size constrain(Size size) {
    return Size(
      size.width.clamp(minWidth, maxWidth),
      size.height.clamp(minHeight, maxHeight),
    );
  }

  BoxConstraints loosen() {
    return BoxConstraints(
      minWidth: 0.0,
      maxWidth: maxWidth,
      minHeight: 0.0,
      maxHeight: maxHeight,
    );
  }

  BoxConstraints copyWith({
    double? minWidth,
    double? maxWidth,
    double? minHeight,
    double? maxHeight,
  }) {
    return BoxConstraints(
      minWidth: minWidth ?? this.minWidth,
      maxWidth: maxWidth ?? this.maxWidth,
      minHeight: minHeight ?? this.minHeight,
      maxHeight: maxHeight ?? this.maxHeight,
    );
  }

  @override
  String toString() =>
      'BoxConstraints(w: $minWidth-$maxWidth, h: $minHeight-$maxHeight)';

  BoxConstraints deflate(EdgeInsets edges) {
    final double horizontal = edges.left + edges.right;
    final double vertical = edges.top + edges.bottom;
    return BoxConstraints(
      minWidth: (minWidth - horizontal).clamp(0.0, double.infinity),
      maxWidth: (maxWidth - horizontal).clamp(0.0, double.infinity),
      minHeight: (minHeight - vertical).clamp(0.0, double.infinity),
      maxHeight: (maxHeight - vertical).clamp(0.0, double.infinity),
    );
  }
}

class EdgeInsets {
  final double left;
  final double top;
  final double right;
  final double bottom;

  const EdgeInsets.fromLTRB(this.left, this.top, this.right, this.bottom);

  const EdgeInsets.all(double value)
      : left = value,
        top = value,
        right = value,
        bottom = value;

  const EdgeInsets.symmetric({double vertical = 0.0, double horizontal = 0.0})
      : left = horizontal,
        top = vertical,
        right = horizontal,
        bottom = vertical;

  Size get collapsedSize => Size(left + right, top + bottom);
}

/// The result of a layout pass.
class Layout {
  final Size size;
  final Offset offset;
  final IDrawable? drawable;
  final List<Layout>? children;
  final int flex;
  final Object? data;

  const Layout({
    required this.size,
    this.offset = Offset.zero,
    this.drawable,
    this.children,
    this.flex = 0,
    this.data,
  });

  Layout copyWith({
    Size? size,
    Offset? offset,
    IDrawable? drawable,
    List<Layout>? children,
    int? flex,
    Object? data,
  }) {
    return Layout(
      size: size ?? this.size,
      offset: offset ?? this.offset,
      drawable: drawable ?? this.drawable,
      children: children ?? this.children,
      flex: flex ?? this.flex,
      data: data ?? this.data,
    );
  }
}

abstract interface class IMeasureable {
  Layout measure(BuildContext context, List<Layout> children);
  BoxConstraints getChildConstraints(BoxConstraints constraints);
}

abstract interface class IDrawable {
  void draw(Canvas canvas, Offset offset, Layout result);
}

class NoOpDrawable implements IDrawable {
  const NoOpDrawable();
  @override
  void draw(Canvas canvas, Offset offset, Layout result) {}
}

mixin Drawable on Widget implements IDrawable {
  @override
  void draw(Canvas canvas, Offset offset, Layout result) {}
}

mixin Measureable on Widget implements IMeasureable {
  @override
  BoxConstraints getChildConstraints(BoxConstraints constraints) => constraints;

  @override
  Layout measure(BuildContext context, List<Layout> children);
}

class Counter extends StatelessWidget with Measureable, Drawable {
  final int count;
  const Counter(this.count, {super.key});

  @override
  Layout measure(BuildContext context, List<Layout> children) {
    return Layout(
      size: const Size(100, 100),
      drawable: this,
    );
  }

  @override
  void draw(Canvas canvas, Offset offset, Layout result) {}

  @override
  Component? build(BuildContext context) {
    return Text(count.toString());
  }
}
