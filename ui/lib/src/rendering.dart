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

  Size get collapsedSize => Size(left + right, top + bottom);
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

  const Layout({
    required this.size,
    this.offset = Offset.zero,
    this.children,
    this.data,
    this.draw,
  });

  Layout copyWith({
    Size? size,
    Offset? offset,
    List<Layout>? children,
    LayoutData? data,
    DrawCallback? draw,
  }) {
    return Layout(
      size: size ?? this.size,
      offset: offset ?? this.offset,
      children: children ?? this.children,
      data: data ?? this.data,
      draw: draw ?? this.draw,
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
