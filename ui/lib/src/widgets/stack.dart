import 'dart:ui';

import 'package:reactor_ui/reactor_ui.dart';
import 'render.dart';
import 'layout_utils.dart';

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
  Component? build() {
    return Render(
      child: child,
      measure: (children) {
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
      },
    );
  }
}

class Stack extends StatelessWidget {
  final List<Component> children;
  final Alignment alignment;

  const Stack({
    super.key,
    required this.children,
    this.alignment = Alignment.topLeft,
  });

  @override
  get props => (children, alignment);

  @override
  Component? build() {
    final constraints = useContext(constraintsContext);

    return Render(
      child: Fragment(children),
      measure: (results) {
        if (results.isEmpty) return const Layout(size: Size.zero);

        double maxWidth = 0;
        double maxHeight = 0;

        // Pass 1: find overall size (from non-positioned or largest child)
        for (final res in results) {
          maxWidth = maxWidth > res.size.width ? maxWidth : res.size.width;
          maxHeight = maxHeight > res.size.height ? maxHeight : res.size.height;
        }

        final size = constraints.constrain(Size(maxWidth, maxHeight));
        final positionedChildren = stackLayout(
          results,
          size,
          alignment,
        );

        return Layout(
          size: size,
          children: positionedChildren,
        );
      },
    );
  }
}
