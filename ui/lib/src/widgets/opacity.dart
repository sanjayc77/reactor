import 'package:reactor_ui/reactor_ui.dart';
import 'render.dart';
import 'dart:ui' as ui;

class Opacity extends StatelessWidget {
  final double opacity;
  final Component child;
  final bool useLayer;

  const Opacity({
    super.key,
    required this.opacity,
    required this.child,
    this.useLayer = false,
  });

  @override
  get props => (opacity, child, useLayer);

  @override
  Component? build() {
    final inheritedOpacity = useContext(opacityContext);
    final effectiveOpacity = inheritedOpacity * opacity;

    if (useLayer) {
      // If a layer is requested, we reset the context for children
      // but tell the renderer to use saveLayer at this boundary.
      return ContextProvider(
        context: opacityContext,
        value: 1.0,
        child: Render(
          isLayer: true,
          // The layer itself gets the full accumulated opacity up to this point
          measure: (children) {
            if (children.isEmpty) return const Layout(size: ui.Size.zero);
            return children.first.copyWith(opacity: effectiveOpacity);
          },
          child: child,
        ),
      );
    }

    // Default "cheap" path: just propagate the alpha via context
    return ContextProvider(
      context: opacityContext,
      value: effectiveOpacity,
      child: child,
    );
  }
}
