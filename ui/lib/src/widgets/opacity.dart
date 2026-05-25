import 'package:reactor_ui/reactor_ui.dart';

/// A component that makes its child partially transparent.
///
/// By default, this uses "cheap" opacity by propagating the alpha value
/// through the context to leaf nodes. If you need correct group transparency
/// for overlapping children, set [useLayer] to true (or use the [Layer]
/// widget directly).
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
  Map<String, dynamic> toDebugJSON() => {
        ...super.toDebugJSON(),
        'opacity': opacity,
        'useLayer': useLayer,
      };

  @override
  Component? build() {
    final inheritedOpacity = useContext(opacityContext);
    final effectiveOpacity = inheritedOpacity * opacity;

    if (useLayer) {
      // Delegate to the Layer widget for compositor-based transparency.
      return Layer(
        opacity: effectiveOpacity,
        child: child,
      );
    }

    // Default "cheap" path: just propagate the alpha via context.
    return ContextProvider(
      context: opacityContext,
      value: effectiveOpacity,
      child: child,
    );
  }
}
