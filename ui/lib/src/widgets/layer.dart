import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';

/// A component that forces a compositor layer (saveLayer) for its subtree.
///
/// Use this when you need "correct" group transparency where overlapping
/// children do not bleed through each other.
class Layer extends StatelessWidget {
  /// The opacity to apply to the entire layer.
  final double opacity;
  final Component child;

  const Layer({
    super.key,
    this.opacity = 1.0,
    required this.child,
  });

  @override
  get props => (opacity, child);

  @override
  Map<String, dynamic> toDebugJSON() => {
        ...super.toDebugJSON(),
        'opacity': opacity,
      };

  @override
  Component? build() {
    // We reset the opacityContext for children to 1.0 because the layer itself
    // will handle the opacity application via saveLayer.
    return ContextProvider(
      context: opacityContext,
      value: 1.0,
      child: Render(
        isLayer: true,
        // The layer itself gets the opacity, which the renderer will use
        // as the alpha for the saveLayer paint.
        measure: (children) {
          if (children.isEmpty) return const Layout(size: ui.Size.zero);
          return children.first.copyWith(opacity: opacity);
        },
        child: child,
      ),
    );
  }
}
