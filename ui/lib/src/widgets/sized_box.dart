import 'dart:ui';
import 'package:reactor_core/reactor_core.dart';
import 'framework.dart';
import 'widget.dart';

class SizedBox extends StatelessWidget {
  final double? width;
  final double? height;
  final Component? child;

  const SizedBox({super.key, this.width, this.height, this.child});

  const SizedBox.expand({super.key, this.child})
      : width = double.infinity,
        height = double.infinity;

  const SizedBox.shrink({super.key, this.child})
      : width = 0.0,
        height = 0.0;

  @override
  Component? build() {
    final constraints = useContext(constraintsContext);

    final tightConstraints = BoxConstraints(
      minWidth: width ?? constraints.minWidth,
      maxWidth: width ?? constraints.maxWidth,
      minHeight: height ?? constraints.minHeight,
      maxHeight: height ?? constraints.maxHeight,
    );

    return Render(
      child: child,
      constraints: tightConstraints,
      measure: (children) {
        final size = tightConstraints.constrain(
          children.isNotEmpty ? children.first.size : Size.zero,
        );
        return Layout(
          size: size,
          children: children.isNotEmpty
              ? [children.first.copyWith(offset: Offset.zero)]
              : null,
        );
      },
    );
  }
}
