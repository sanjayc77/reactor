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
      painter: BoxPainter(color),
      delegate: const FillLayoutDelegate(),
    );
  }
}

class BoxPainter extends Painter {
  final Color color;

  const BoxPainter(this.color);

  @override
  get props => (color,);

  @override
  void draw(PaintContext ctx, Offset offset, Layout layout) {
    final paint = Paint()..color = ctx.theme.resolve(color);
    ctx.canvas.drawRect(offset & layout.size, paint);
  }
}
