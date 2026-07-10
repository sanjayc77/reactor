import 'dart:ui';

import 'package:reactor_ui/reactor_ui.dart';

class Positioned extends StatelessWidget {
  final double? left;
  final double? top;
  final double? right;
  final double? bottom;
  final double? width;
  final double? height;
  final Component child;

  const Positioned({
    super.key,
    this.left,
    this.top,
    this.right,
    this.bottom,
    this.width,
    this.height,
    required this.child,
  });

  @override
  get props => (left, top, right, bottom, width, height, child);

  @override
  Map<String, dynamic> toDebugJSON() => {
    ...super.toDebugJSON(),
    'left': left,
    'top': top,
    'right': right,
    'bottom': bottom,
    'width': width,
    'height': height,
  };

  @override
  Component? build() {
    return Render(
      child: child,
      delegate: PositionedLayoutDelegate(
        left: left,
        top: top,
        right: right,
        bottom: bottom,
        width: width,
        height: height,
      ),
    );
  }
}

class PositionedLayoutDelegate extends LayoutDelegate {
  final double? left;
  final double? top;
  final double? right;
  final double? bottom;
  final double? width;
  final double? height;

  const PositionedLayoutDelegate({
    this.left,
    this.top,
    this.right,
    this.bottom,
    this.width,
    this.height,
  });

  @override
  get props => (left, top, right, bottom, width, height);

  @override
  Layout performLayout(BoxConstraints constraints, List<Layout> children) {
    if (children.isEmpty) return const Layout(size: Size.zero);
    return children.first.copyWith(
      data: StackLayoutData(
        left: left,
        top: top,
        right: right,
        bottom: bottom,
        width: width,
        height: height,
      ),
    );
  }
}

class Stack extends StatelessWidget {
  final List<Component> children;
  final Alignment alignment;

  const Stack({
    super.key,
    super.classes,
    super.styles,
    required this.children,
    this.alignment = Alignment.topLeft,
  });

  @override
  get props => (classes, styles, Fragment(children), alignment);

  @override
  Map<String, dynamic> toDebugJSON() => {
    ...super.toDebugJSON(),
    'alignment': alignment.toString(),
  };

  @override
  Component? build() {
    int i = 0;
    final wrappedChildren = children.map((child) {
      final index = i++;
      return ContextProvider<SiblingMetadata?>(
        context: siblingMetadataContext,
        value: SiblingMetadata(index: index, siblings: children),
        child: child,
      );
    }).toList();

    return Render(
      child: Fragment(wrappedChildren),
      delegate: StackLayoutDelegate(alignment: alignment),
    );
  }
}

class StackLayoutDelegate extends LayoutDelegate {
  final Alignment alignment;

  const StackLayoutDelegate({required this.alignment});

  @override
  get props => (alignment,);

  @override
  Layout performLayout(BoxConstraints constraints, List<Layout> children) {
    if (children.isEmpty) return const Layout(size: Size.zero);

    double maxWidth = 0;
    double maxHeight = 0;

    // Pass 1: find overall size (from non-positioned or largest child)
    for (final res in children) {
      maxWidth = maxWidth > res.size.width ? maxWidth : res.size.width;
      maxHeight = maxHeight > res.size.height ? maxHeight : res.size.height;
    }

    final size = constraints.constrain(Size(maxWidth, maxHeight));
    final positionedChildren = stackLayout(children, size, alignment);

    return Layout(size: size, children: positionedChildren);
  }
}

/// Helper to resolve positioning for children that may have [StackLayoutData].
List<Layout> stackLayout(List<Layout> results, Size size, Alignment alignment) {
  final List<Layout> positionedChildren = [];

  for (final res in results) {
    final data = res.data;
    double? x, y;
    double width = res.size.width;
    double height = res.size.height;

    if (data case StackLayoutData(
      :final left,
      :final top,
      :final right,
      :final bottom,
      width: final w,
      height: final h,
    )) {
      x = left;
      y = top;
      if (w != null) width = w;
      if (h != null) height = h;

      if (x == null && right != null) {
        x = size.width - width - right;
      }
      if (y == null && bottom != null) {
        y = size.height - height - bottom;
      }

      // Alignment fallback
      final remaining = Size(size.width - width, size.height - height);
      x ??= alignment.resolve(remaining).dx;
      y ??= alignment.resolve(remaining).dy;
    } else {
      final offset = alignment.resolve(
        Size(size.width - width, size.height - height),
      );
      x = offset.dx;
      y = offset.dy;
    }

    positionedChildren.add(
      res.copyWith(offset: Offset(x, y), size: Size(width, height)),
    );
  }

  return positionedChildren;
}
