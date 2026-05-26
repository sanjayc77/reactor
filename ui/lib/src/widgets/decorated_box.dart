import 'dart:ui';
import 'package:reactor_ui/reactor_ui.dart';

class DecoratedBox extends StatelessWidget {
  final BoxDecoration decoration;
  final Component? child;

  const DecoratedBox({super.key, required this.decoration, this.child});

  @override
  get props => (decoration, child);

  @override
  Map<String, dynamic> toDebugJSON() => {
        ...super.toDebugJSON(),
        'decoration': decoration.toString(),
      };

  @override
  Component? build() {
    final constraints = useContext(constraintsContext);

    return Render(
      child: child,
      measure: (children) {
        final size = constraints.constrain(
          children.isNotEmpty ? children.first.size : Size.zero,
        );
        return DecoratedLayout(
          size: size,
          decoration: decoration,
          children: children.isNotEmpty
              ? [children.first.copyWith(offset: Offset.zero)]
              : null,
        );
      },
    );
  }
}

class DecoratedLayout extends Layout {
  final BoxDecoration decoration;

  const DecoratedLayout({
    required super.size,
    required this.decoration,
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

  void _draw(
      Canvas canvas, Offset offset, Layout layout, ThemeData theme) {
    final rect = offset & layout.size;
    if (!rect.isFinite) return;

    // 1. Shadows
    if (decoration.boxShadow != null) {
      for (final shadow in decoration.boxShadow!) {
        final shadowRect =
            rect.shift(shadow.offset).inflate(shadow.spreadRadius);
        final paint = shadow.toPaint();
        if (decoration.borderRadius != null) {
          canvas.drawRRect(
              decoration.borderRadius!.toRRect(shadowRect), paint);
        } else {
          canvas.drawRect(shadowRect, paint);
        }
      }
    }

    // 2. Main Box
    final paint = Paint();
    final color = theme.resolve(decoration.color);
    if (decoration.gradient != null) {
      paint.shader = decoration.gradient!.toPaint(rect).shader;
    } else if (decoration.color != null) {
      paint.color = color;
    }

    if (decoration.color != null || decoration.gradient != null) {
      if (decoration.borderRadius != null) {
        canvas.drawRRect(decoration.borderRadius!.toRRect(rect), paint);
      } else {
        canvas.drawRect(rect, paint);
      }
    }

    // 3. Border
    if (decoration.border != null) {
      final border = decoration.border!;
      if (border.isUniform) {
        final borderColor = theme.resolve(border.top.color);
        final borderPaint = Paint()
          ..color = borderColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = border.top.width;
        if (decoration.borderRadius != null) {
          canvas.drawRRect(
              decoration.borderRadius!.toRRect(rect), borderPaint);
        } else {
          canvas.drawRect(rect, borderPaint);
        }
      } else {
        final paint = Paint()..style = PaintingStyle.stroke;

        if (border.top.isVisible) {
          paint.color = theme.resolve(border.top.color);
          paint.strokeWidth = border.top.width;
          canvas.drawLine(rect.topLeft, rect.topRight, paint);
        }
        if (border.right.isVisible) {
          paint.color = theme.resolve(border.right.color);
          paint.strokeWidth = border.right.width;
          canvas.drawLine(rect.topRight, rect.bottomRight, paint);
        }
        if (border.bottom.isVisible) {
          paint.color = theme.resolve(border.bottom.color);
          paint.strokeWidth = border.bottom.width;
          canvas.drawLine(rect.bottomLeft, rect.bottomRight, paint);
        }
        if (border.left.isVisible) {
          paint.color = theme.resolve(border.left.color);
          paint.strokeWidth = border.left.width;
          canvas.drawLine(rect.topLeft, rect.bottomLeft, paint);
        }
      }
    }
  }

  @override
  DecoratedLayout copyWith({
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
    return DecoratedLayout(
      size: size ?? this.size,
      offset: offset ?? this.offset,
      decoration: decoration,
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
      super == other &&
      other is DecoratedLayout &&
      decoration == other.decoration;

  @override
  int get hashCode => Object.hash(super.hashCode, decoration);
}
