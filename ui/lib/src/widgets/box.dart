import 'dart:ui';
import 'package:reactor_ui/reactor_ui.dart';

/// A universal layout and drawing surface widget that can apply visual
/// decorations (fill, border, radius, shadow) and constraints to a child.
///
/// It acts as the core drawing primitive, similar to HTML's `div` or
/// Flutter's `Container`. If no visual properties, padding, size, or
/// constraints are defined, it optimizes out the [Render] node and serves
/// as a no-op passthrough.
class Box extends StatelessWidget {
  final Color? color;
  final Size? size;
  final EdgeInsets? padding;
  final Border? border;
  final double? borderRadius;
  final List<BoxShadow>? boxShadow;
  final BoxConstraints? constraints;
  final Component? child;

  const Box({
    super.key,
    super.classes,
    super.styles,
    this.color,
    this.size,
    this.padding,
    this.border,
    this.borderRadius,
    this.boxShadow,
    this.constraints,
    this.child,
  });

  @override
  get props => (
    classes,
    styles,
    color,
    size,
    padding,
    border,
    borderRadius,
    boxShadow,
    constraints,
    child,
  );

  @override
  Map<String, dynamic> toDebugJSON() => {
    ...super.toDebugJSON(),
    'color': color.toString(),
    'size': size.toString(),
    if (padding != null) 'padding': padding.toString(),
    if (border != null) 'border': border.toString(),
    if (borderRadius != null) 'borderRadius': borderRadius,
    if (boxShadow != null) 'boxShadow': boxShadow.toString(),
    if (constraints != null) 'constraints': constraints.toString(),
  };

  @override
  Component? build() {
    final parentConstraints = useContext(constraintsContext);
    var resolvedConstraints = constraints != null
        ? parentConstraints.enforce(constraints!)
        : parentConstraints;

    if (size != null) {
      final finalSize = resolvedConstraints.constrain(size!);
      resolvedConstraints = BoxConstraints.tight(finalSize);
    }

    Component? innerChild = child;

    // Wrap child in Padding internally if padding is specified
    if (padding != null && padding != EdgeInsets.zero) {
      innerChild = Padding(
        padding: padding!,
        child: child ?? const SizedBox.shrink(),
      );
    }

    final hasVisuals =
        color != null ||
        border != null ||
        borderRadius != null ||
        boxShadow != null;

    // Zero-overhead passthrough optimization:
    if (!hasVisuals &&
        constraints == null &&
        size == null &&
        padding == null &&
        classes == null &&
        styles == null) {
      return child;
    }

    return Render(
      child: innerChild,
      constraints: (constraints != null || size != null)
          ? resolvedConstraints
          : null,
      painter: hasVisuals
          ? StylePainter(
              color: color,
              border: border,
              borderRadius: borderRadius,
              boxShadow: boxShadow,
            )
          : null,
      delegate: const DecoratedBoxLayoutDelegate(),
    );
  }
}
