import 'dart:ui' as ui;

import 'package:reactor_ui/reactor_ui.dart';

class Transform extends StatelessWidget {
  final Matrix4 transform;
  final Component child;
  final Alignment? alignment;
  final ui.Offset? origin;

  const Transform({
    super.key,
    required this.transform,
    required this.child,
    this.alignment,
    this.origin,
  });

  Transform.rotate({
    super.key,
    required double angle,
    required this.child,
    this.alignment = Alignment.center,
    this.origin,
  }) : transform = Matrix4.rotationZ(angle);

  Transform.scale({
    super.key,
    required double scale,
    required this.child,
    this.alignment = Alignment.center,
    this.origin,
  }) : transform = Matrix4.diagonal3Values(scale, scale, 1.0);

  Transform.translate({
    super.key,
    required ui.Offset offset,
    required this.child,
  }) : transform = Matrix4.translationValues(offset.dx, offset.dy, 0.0),
       alignment = null,
       origin = null;

  @override
  get props => (transform, child, alignment, origin);

  @override
  Map<String, dynamic> toDebugJSON() => {
    ...super.toDebugJSON(),
    'transform': transform.toString(),
    'alignment': alignment.toString(),
    'origin': origin.toString(),
  };

  @override
  Component? build() {
    return Render(
      child: child,
      delegate: TransformLayoutDelegate(
        transform: transform,
        alignment: alignment,
        origin: origin,
      ),
    );
  }
}

class TransformLayoutDelegate extends LayoutDelegate {
  final Matrix4 transform;
  final Alignment? alignment;
  final ui.Offset? origin;

  const TransformLayoutDelegate({
    required this.transform,
    this.alignment,
    this.origin,
  });

  @override
  get props => (transform, alignment, origin);

  @override
  Layout performLayout(BoxConstraints constraints, List<Layout> children) {
    if (children.isEmpty) return const Layout(size: ui.Size.zero);

    final childLayout = children.first;
    Matrix4 effectiveTransform = transform;

    if (alignment != null || origin != null) {
      final ui.Offset translation =
          (alignment?.resolve(childLayout.size) ?? ui.Offset.zero) +
          (origin ?? ui.Offset.zero);
      effectiveTransform =
          Matrix4.translationValues(translation.dx, translation.dy, 0.0) *
          transform *
          Matrix4.translationValues(-translation.dx, -translation.dy, 0.0);
    }

    if (effectiveTransform == Matrix4.identity()) {
      return childLayout;
    }

    return childLayout.copyWith(transform: effectiveTransform);
  }
}
