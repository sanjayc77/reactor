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
          final borderPaint = Paint()
            ..color = decoration.border!.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = decoration.border!.width;
          if (decoration.borderRadius != null) {
            canvas.drawRRect(
                decoration.borderRadius!.toRRect(rect), borderPaint);
          } else {
            canvas.drawRect(rect, borderPaint);
          }
        }
      },
    );
  }
}
