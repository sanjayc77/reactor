import 'dart:ui';

import 'package:reactor_ui/reactor_ui.dart';
import '../system/layout_traversal.dart';

/// A component that bridges the standard build tree with the layout and draw
/// passes.
///
/// It coordinates the measurement of itself and its children, then "yeets" the
/// resulting [Layout] data up the tree. These results are gathered by the
/// nearest ancestor boundary or the root renderer to construct the final
/// scene graph.
class Render extends Component {
  final Component? child;

  /// The constraints to provide to the child.
  /// If null, the parent's constraints are passed through.
  final BoxConstraints? constraints;

  /// Defines how to measure this fragment and its children.
  /// If null, defaults to a passthrough that returns the first child's layout.
  final LayoutCallback measure;

  /// Whether this render node should force a compositor layer (saveLayer).
  final bool isLayer;

  /// Whether this render node should participate in hit testing.
  final bool hitTestable;

  const Render({
    Key? key,
    this.child,
    this.constraints,
    LayoutCallback? measure,
    this.isLayer = false,
    this.hitTestable = true,
  }) : measure = measure ?? passthrough,
       super(key: key);

  @override
  Map<String, dynamic> toDebugJSON() => {
    ...super.toDebugJSON(),
    'constraints': constraints.toString(),
    'isLayer': isLayer,
  };

  @override
  Iterable<Component>? render() {
    final fiber = useFiber();
    final theme = useContext(themeContext);
    final inheritedOpacity = useContext(opacityContext);

    // Optimization: Leaf nodes don't need to Gather or subscribe to context.
    // They only need to measure and draw themselves.
    if (child == null) {
      final layout = measure(const []);
      return Yeet(
        value: _finalizeLayout(layout, fiber, theme, inheritedOpacity),
      );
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
        return Yeet(
          value: _finalizeLayout(layout, fiber, theme, inheritedOpacity),
        );
      },
    );
  }

  /// Finalizes the layout by applying inherited theme and opacity.
  Layout _finalizeLayout(
    Layout layout,
    IFiber fiber,
    ThemeData theme,
    double inheritedOpacity,
  ) {
    // Multiply the opacity by the inherited opacity.
    final effectiveOpacity = (layout.opacity ?? 1.0) * inheritedOpacity;

    final finalized = layout.copyWith(
      theme: theme,
      opacity: effectiveOpacity,
      isLayer: isLayer,
      fiber: layout.fiber ?? fiber,
      hitTestable: hitTestable && layout.hitTestable,
    );

    registerLayout(fiber, finalized);
    return finalized;
  }

  /// Default layout measure that returns the first child's layout.
  static Layout passthrough(List<Layout> children) {
    if (children.isEmpty) return const Layout(size: Size.zero);
    return children.first;
  }
}
