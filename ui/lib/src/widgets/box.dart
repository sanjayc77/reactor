import 'dart:ui';
import 'package:reactor_core/reactor_core.dart';
import 'framework.dart';
import 'widget.dart';

class Box extends StatelessWidget {
  final Color color;
  final Size? size;
  final Component? child;

  const Box({super.key, required this.color, this.size, this.child});

  @override
  Component? build() {
    final constraints = useContext(constraintsContext);
    final paint = useMemo(() => Paint()..color = color, [color]);

    final finalSize = constraints.constrain(size ?? Size.infinite);

    return Render(
      child: child,
      constraints: BoxConstraints.tight(finalSize),
      measure: (children) => Layout(
        size: finalSize,
        children: children.isNotEmpty
            ? [children.first.copyWith(offset: Offset.zero)]
            : null,
      ),
      draw: (canvas, offset, layout) {
        canvas.drawRect(offset & layout.size, paint);
      },
    );
  }
}

class ColoredBox extends Box {
  const ColoredBox({super.key, required super.color, super.child});
}
