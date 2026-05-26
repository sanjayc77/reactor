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
      measure: (children) => BoxLayout(
        size: finalSize,
        color: color,
        children: children.isNotEmpty
            ? [children.first.copyWith(offset: Offset.zero)]
            : null,
      ),
    );
  }
}

class BoxLayout extends Layout {
  final Color color;

  const BoxLayout({
    required super.size,
    required this.color,
    super.offset,
    super.children,
    super.data,
    super.transform,
    super.opacity,
    super.isLayer = false,
    super.theme,
  });

  @override
  DrawCallback? get draw => _draw;

  void _draw(Canvas canvas, Offset offset, Layout layout, ThemeData theme) {
    final paint = Paint()..color = theme.resolve(color);
    canvas.drawRect(offset & layout.size, paint);
  }

  @override
  BoxLayout copyWith({
    Size? size,
    Offset? offset,
    List<Layout>? children,
    LayoutData? data,
    DrawCallback? draw,
    Matrix4? transform,
    double? opacity,
    bool? isLayer,
    ThemeData? theme,
  }) {
    return BoxLayout(
      size: size ?? this.size,
      offset: offset ?? this.offset,
      color: color,
      children: children ?? this.children,
      data: data ?? this.data,
      transform: transform ?? this.transform,
      opacity: opacity ?? this.opacity,
      isLayer: isLayer ?? this.isLayer,
      theme: theme ?? this.theme,
    );
  }

  @override
  bool operator ==(Object other) =>
      super == other && other is BoxLayout && color == other.color;

  @override
  int get hashCode => Object.hash(super.hashCode, color);
}
