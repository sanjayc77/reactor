import 'dart:ui';
import 'dart:ui' as ui;
import 'package:vector_math/vector_math_64.dart' show Matrix4;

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

enum FlexFit {
  tight,
  loose,
}

abstract class LayoutData {
  const LayoutData();
}

class FlexLayoutData extends LayoutData {
  final int flex;
  final FlexFit fit;
  const FlexLayoutData({this.flex = 0, this.fit = FlexFit.loose});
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

  const EdgeInsets.only({
    this.left = 0.0,
    this.top = 0.0,
    this.right = 0.0,
    this.bottom = 0.0,
  });

  Size get collapsedSize => Size(left + right, top + bottom);
}

class Alignment {
  final double x;
  final double y;

  const Alignment(this.x, this.y);

  static const Alignment topLeft = Alignment(-1.0, -1.0);
  static const Alignment topCenter = Alignment(0.0, -1.0);
  static const Alignment topRight = Alignment(1.0, -1.0);
  static const Alignment centerLeft = Alignment(-1.0, 0.0);
  static const Alignment center = Alignment(0.0, 0.0);
  static const Alignment centerRight = Alignment(1.0, 0.0);
  static const Alignment bottomLeft = Alignment(-1.0, 1.0);
  static const Alignment bottomCenter = Alignment(0.0, 1.0);
  static const Alignment bottomRight = Alignment(1.0, 1.0);

  Offset resolve(Size size) {
    final double centerX = size.width / 2.0;
    final double centerY = size.height / 2.0;
    return Offset(
      centerX + x * centerX,
      centerY + y * centerY,
    );
  }

  Offset withinRect(Rect rect) {
    final double halfWidth = rect.width / 2.0;
    final double halfHeight = rect.height / 2.0;
    return Offset(
      rect.left + halfWidth + x * halfWidth,
      rect.top + halfHeight + y * halfHeight,
    );
  }
}

class BorderRadius {
  final double topLeft;
  final double topRight;
  final double bottomLeft;
  final double bottomRight;

  const BorderRadius.all(double radius)
      : topLeft = radius,
        topRight = radius,
        bottomLeft = radius,
        bottomRight = radius;

  const BorderRadius.only({
    this.topLeft = 0.0,
    this.topRight = 0.0,
    this.bottomLeft = 0.0,
    this.bottomRight = 0.0,
  });

  const BorderRadius.circular(double radius) : this.all(radius);

  static const BorderRadius zero = BorderRadius.all(0.0);

  RRect toRRect(Rect rect) {
    return RRect.fromRectAndCorners(
      rect,
      topLeft: Radius.circular(topLeft),
      topRight: Radius.circular(topRight),
      bottomLeft: Radius.circular(bottomLeft),
      bottomRight: Radius.circular(bottomRight),
    );
  }
}

class BoxShadow {
  final Color color;
  final Offset offset;
  final double blurRadius;
  final double spreadRadius;

  const BoxShadow({
    this.color = const Color(0xFF000000),
    this.offset = Offset.zero,
    this.blurRadius = 0.0,
    this.spreadRadius = 0.0,
  });

  Paint toPaint() {
    return Paint()
      ..color = color
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, blurRadius);
  }
}

abstract class DecorationGradient {
  const DecorationGradient();
  ui.Paint toPaint(ui.Rect rect);
}

class LinearGradient extends DecorationGradient {
  final List<ui.Color> colors;
  final List<double>? stops;
  final Alignment begin;
  final Alignment end;
  final ui.TileMode tileMode;

  const LinearGradient({
    required this.colors,
    this.stops,
    this.begin = Alignment.centerLeft,
    this.end = Alignment.centerRight,
    this.tileMode = ui.TileMode.clamp,
  });

  @override
  ui.Paint toPaint(ui.Rect rect) {
    return ui.Paint()
      ..shader = ui.Gradient.linear(
        begin.withinRect(rect),
        end.withinRect(rect),
        colors,
        stops,
        tileMode,
      );
  }
}

class BoxDecoration {
  final ui.Color? color;
  final DecorationGradient? gradient;
  final BorderRadius? borderRadius;
  final List<BoxShadow>? boxShadow;
  final Border? border;

  const BoxDecoration({
    this.color,
    this.gradient,
    this.borderRadius,
    this.boxShadow,
    this.border,
  });
}

class Border {
  final Color color;
  final double width;
  const Border({this.color = const Color(0xFF000000), this.width = 1.0});
}

typedef DrawCallback = void Function(
    Canvas canvas, Offset offset, Layout layout);

typedef LayoutCallback = Layout Function(List<Layout> children);

/// The result of a layout pass.
class Layout {
  final Size size;
  final Offset offset;
  final List<Layout>? children;
  final LayoutData? data;
  final DrawCallback? draw;

  final Matrix4? transform;
  final double? opacity;

  const Layout({
    required this.size,
    this.offset = Offset.zero,
    this.children,
    this.data,
    this.draw,
    this.transform,
    this.opacity,
  });

  Layout copyWith({
    Size? size,
    Offset? offset,
    List<Layout>? children,
    LayoutData? data,
    DrawCallback? draw,
    Matrix4? transform,
    double? opacity,
  }) {
    return Layout(
      size: size ?? this.size,
      offset: offset ?? this.offset,
      children: children ?? this.children,
      data: data ?? this.data,
      draw: draw ?? this.draw,
      transform: transform ?? this.transform,
      opacity: opacity ?? this.opacity,
    );
  }
}

/// A component that bridges the standard build tree with the layout and draw passes.
///
/// It coordinates the measurement of itself and its children, then "yeets" the
/// resulting [Layout] data up the tree. These results are gathered by the
/// nearest ancestor boundary or the root renderer to construct the final scene graph.
class Render extends Component {
  final Component? child;

  /// The constraints to provide to the child.
  /// If null, the parent's constraints are passed through.
  final BoxConstraints? constraints;

  /// Defines how to measure this fragment and its children.
  /// If null, defaults to a passthrough that returns the first child's layout.
  final LayoutCallback measure;

  /// Defines how to paint this fragment.
  final DrawCallback? draw;

  const Render({
    super.key,
    this.child,
    this.constraints,
    LayoutCallback? measure,
    this.draw,
  }) : this.measure = measure ?? passthrough;

  @override
  Iterable<Component>? render() {
    // Optimization: Leaf nodes don't need to Gather or subscribe to context.
    // They only need to measure and draw themselves.
    if (child == null) {
      final layout = measure(const []);
      return Yeet(value: layout.copyWith(draw: draw));
    }

    // Constraints received from parent.
    final parentConstraints = useContext(constraintsContext);
    // If child adjust constraints.
    final innerConstraints = constraints ?? parentConstraints;

    // Use Gather to gather all children and then call measure.
    // If the constraints are not same as parent, we wrap the child in a
    // ContextProvider to provide the new constraints to the child.
    return Gather<Layout>(
      children: [
        innerConstraints == parentConstraints
            ? child!
            : ContextProvider(
                context: constraintsContext,
                value: innerConstraints,
                child: child!,
              ),
      ],
      then: (results) {
        final layout = measure(results);
        return Yeet(value: layout.copyWith(draw: draw));
      },
    );
  }

  /// Default layout measure that returns the first child's layout.
  static Layout passthrough(List<Layout> children) {
    if (children.isEmpty) return const Layout(size: Size.zero);
    return children.first;
  }
}
