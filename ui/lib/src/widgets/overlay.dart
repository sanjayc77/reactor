import 'package:reactor_ui/reactor_ui.dart';

/// A widget that declaratively spawns an overlay child.
class Overlay extends StatelessWidget {
  /// The child component tree to render inside the overlay container.
  final Component child;

  /// The position and anchoring strategy for this overlay.
  final OverlayPosition position;

  /// Creates a new declarative [Overlay] instance.
  const Overlay({
    super.key,
    required this.child,
    this.position = const ViewportPosition(alignment: Alignment.topLeft),
  });

  @override
  get props => (child, position);

  @override
  Component? build() {
    final fiber = useFiber() as Fiber;
    final parentFiber = fiber.parent!;
    final viewportConstraints = useContext(overlayViewportConstraintsContext);
    final looseConstraints = viewportConstraints.loosen();

    return Quote(
      portal: overlayPortal,
      children: [
        ContextProvider<BoxConstraints>(
          context: constraintsContext,
          value: looseConstraints,
          child: Render(
            child: child,
            measure: (results) {
              final layout = Render.passthrough(results);
              return layout.copyWith(
                data: OverlayLayoutData(
                  anchorFiber: parentFiber,
                  position: position,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
