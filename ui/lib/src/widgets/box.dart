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
        painter: BoxPainter(color),
        children: children.isNotEmpty
            ? [children.first.copyWith(offset: Offset.zero)]
            : null,
      ),
    );
  }
}

class BoxPainter extends Painter {
  final Color color;

  const BoxPainter(this.color);

  @override
  void draw(Canvas canvas, Offset offset, Layout layout, ThemeData theme) {
    final paint = Paint()..color = theme.resolve(color);
    canvas.drawRect(offset & layout.size, paint);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is BoxPainter && color == other.color);

  @override
  int get hashCode => color.hashCode;
}
