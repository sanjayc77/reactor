import 'dart:ui' as ui;

import 'package:reactor_ui/reactor_ui.dart';

class SizedBox extends StatelessWidget {
  final double? width;
  final double? height;
  final Component? child;

  const SizedBox({
    super.key,
    super.styles,
    this.width,
    this.height,
    this.child,
  });

  const SizedBox.expand({super.key, super.styles, this.child})
    : width = double.infinity,
      height = double.infinity;

  const SizedBox.shrink({super.key, super.styles, this.child})
    : width = 0.0,
      height = 0.0;

  @override
  get props => (width, height, child);

  @override
  Map<String, dynamic> toDebugJSON() => {
    ...super.toDebugJSON(),
    'width': width,
    'height': height,
  };

  @override
  Component? build() {
    final constraints = useContext(constraintsContext);

    final double? resolvedWidth = width == double.infinity
        ? (constraints.maxWidth == double.infinity
              ? null
              : constraints.maxWidth)
        : width;
    final double? resolvedHeight = height == double.infinity
        ? (constraints.maxHeight == double.infinity
              ? null
              : constraints.maxHeight)
        : height;

    final tightConstraints = BoxConstraints(
      minWidth: resolvedWidth ?? constraints.minWidth,
      maxWidth: resolvedWidth ?? constraints.maxWidth,
      minHeight: resolvedHeight ?? constraints.minHeight,
      maxHeight: resolvedHeight ?? constraints.maxHeight,
    );

    return Render(
      child: child,
      constraints: tightConstraints,
      delegate: const SizedBoxLayoutDelegate(),
    );
  }
}

class SizedBoxLayoutDelegate extends LayoutDelegate {
  const SizedBoxLayoutDelegate();

  @override
  Layout performLayout(BoxConstraints constraints, List<Layout> children) {
    final size = constraints.constrain(
      children.isNotEmpty ? children.first.size : ui.Size.zero,
    );
    return Layout(
      size: size,
      children: children.isNotEmpty
          ? [children.first.copyWith(offset: ui.Offset.zero)]
          : null,
    );
  }
}
