import 'dart:ui';

import 'package:reactor_ui/reactor_ui.dart';

class Box extends StatelessWidget {
  final Color color;
  final Size? size;
  final Component? child;

  const Box({super.key, required this.color, this.size, this.child});

  @override
  get props => (color, size, child);

  @override
  Map<String, dynamic> toDebugJSON() => {
        ...super.toDebugJSON(),
        'color': color.toString(),
        'size': size.toString(),
      };

  @override
  Component? build() {
    final constraints = useContext(constraintsContext);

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
      draw: (canvas, offset, layout, theme) {
        final paint = Paint()..color = theme.resolve(color);
        canvas.drawRect(offset & layout.size, paint);
      },
    );
  }
}

class ColoredBox extends Box {
  const ColoredBox({super.key, required super.color, super.child});
}
