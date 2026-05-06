import 'dart:ui';

import 'package:reactor_ui/reactor_ui.dart';
import 'render.dart';

class DecoratedBox extends StatelessWidget {
  final BoxDecoration decoration;
  final Component? child;

  const DecoratedBox({super.key, required this.decoration, this.child});

  @override
  Component? build() {
    final constraints = useContext(constraintsContext);

    return Render(
      child: child,
      measure: (children) {
        final size = constraints.constrain(
          children.isNotEmpty ? children.first.size : Size.zero,
        );
        return Layout(
          size: size,
          children: children.isNotEmpty
              ? [children.first.copyWith(offset: Offset.zero)]
              : null,
        );
      },
      draw: (canvas, offset, layout) {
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
        if (decoration.gradient != null) {
          paint.shader = decoration.gradient!.toPaint(rect).shader;
        } else if (decoration.color != null) {
          paint.color = decoration.color!;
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
            final borderPaint = Paint()
              ..color = border.top.color
              ..style = PaintingStyle.stroke
              ..strokeWidth = border.top.width;
            if (decoration.borderRadius != null) {
              canvas.drawRRect(
                  decoration.borderRadius!.toRRect(rect), borderPaint);
            } else {
              canvas.drawRect(rect, borderPaint);
            }
          } else {
            // Draw individual sides. Currently only supports straight edges (no BorderRadius).
            final paint = Paint()..style = PaintingStyle.stroke;

            if (border.top.isVisible) {
              paint.color = border.top.color;
              paint.strokeWidth = border.top.width;
              canvas.drawLine(rect.topLeft, rect.topRight, paint);
            }
            if (border.right.isVisible) {
              paint.color = border.right.color;
              paint.strokeWidth = border.right.width;
              canvas.drawLine(rect.topRight, rect.bottomRight, paint);
            }
            if (border.bottom.isVisible) {
              paint.color = border.bottom.color;
              paint.strokeWidth = border.bottom.width;
              canvas.drawLine(rect.bottomLeft, rect.bottomRight, paint);
            }
            if (border.left.isVisible) {
              paint.color = border.left.color;
              paint.strokeWidth = border.left.width;
              canvas.drawLine(rect.topLeft, rect.bottomLeft, paint);
            }
          }
        }
      },
    );
  }
}
