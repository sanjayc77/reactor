import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import 'layout_traversal.dart';

/// The behavior of an overlay when it collides with viewport boundaries.
enum CollisionBehavior {
  /// Do not adjust position on collision; overlay may overflow the screen.
  none,

  /// Shift the overlay to fit inside the viewport boundaries.
  shift,

  /// Flip the overlay direction relative to its anchor if it overflows.
  flip,

  /// Flip the overlay direction first; if it still overflows, shift it to fit.
  flipFit,
}

/// A sealed base class representing different overlay positioning strategies.
sealed class OverlayPosition {
  /// Default const constructor for sub-classes.
  const OverlayPosition();

  /// Positions the overlay relative to the viewport.
  const factory OverlayPosition.viewport({
    Alignment alignment,
    ui.Offset offset,
    CollisionBehavior collisionBehavior,
  }) = ViewportPosition;

  /// Positions the overlay at a specific absolute global screen position.
  const factory OverlayPosition.absolute({
    required ui.Offset globalPosition,
    Alignment overlayAlignment,
    CollisionBehavior collisionBehavior,
  }) = AbsolutePosition;

  /// Positions the overlay anchored to another component (its parent fiber).
  const factory OverlayPosition.anchored({
    Alignment anchorAlignment,
    Alignment overlayAlignment,
    ui.Offset offset,
    CollisionBehavior collisionBehavior,
  }) = AnchoredPosition;

  /// Positions the overlay at a local offset relative to its anchor component.
  const factory OverlayPosition.relative({
    required ui.Offset localOffset,
    Alignment overlayAlignment,
    ui.Offset offset,
    CollisionBehavior collisionBehavior,
  }) = RelativeOffsetPosition;
}

/// Positioning strategy that places the overlay relative to the screen
/// viewport.
class ViewportPosition extends OverlayPosition {
  /// The alignment of the overlay within the viewport.
  final Alignment alignment;

  /// The offset distance from the aligned position.
  final ui.Offset offset;

  /// The bounds collision fitting strategy.
  final CollisionBehavior collisionBehavior;

  /// Creates a new [ViewportPosition] configuration.
  const ViewportPosition({
    this.alignment = Alignment.center,
    this.offset = ui.Offset.zero,
    this.collisionBehavior = CollisionBehavior.none,
  });
}

/// Positioning strategy that places the overlay at a specific absolute global
/// screen coordinate.
class AbsolutePosition extends OverlayPosition {
  /// The absolute global coordinate on the screen.
  final ui.Offset globalPosition;

  /// The alignment point of the overlay placed at [globalPosition].
  final Alignment overlayAlignment;

  /// The bounds collision fitting strategy.
  final CollisionBehavior collisionBehavior;

  /// Creates a new [AbsolutePosition] configuration.
  const AbsolutePosition({
    required this.globalPosition,
    this.overlayAlignment = Alignment.topLeft,
    this.collisionBehavior = CollisionBehavior.none,
  });
}

/// Positioning strategy that places the overlay anchored relative to another
/// component.
class AnchoredPosition extends OverlayPosition {
  /// The alignment point of the anchor component.
  final Alignment anchorAlignment;

  /// The alignment point of the overlay relative to the anchor's alignment
  /// point.
  final Alignment overlayAlignment;

  /// Additional offset to apply to the positioned overlay.
  final ui.Offset offset;

  /// The bounds collision fitting strategy.
  final CollisionBehavior collisionBehavior;

  /// Creates a new [AnchoredPosition] configuration.
  const AnchoredPosition({
    this.anchorAlignment = Alignment.bottomLeft,
    this.overlayAlignment = Alignment.topLeft,
    this.offset = ui.Offset.zero,
    this.collisionBehavior = CollisionBehavior.none,
  });
}

/// Positioning strategy that places the overlay relative to a specific local
/// offset of the anchor.
class RelativeOffsetPosition extends OverlayPosition {
  /// The local coordinate offset relative to the anchor component.
  final ui.Offset localOffset;

  /// The alignment point of the overlay positioned at [localOffset].
  final Alignment overlayAlignment;

  /// Additional offset to apply to the positioned overlay.
  final ui.Offset offset;

  /// The bounds collision fitting strategy.
  final CollisionBehavior collisionBehavior;

  /// Creates a new [RelativeOffsetPosition] configuration.
  const RelativeOffsetPosition({
    required this.localOffset,
    this.overlayAlignment = Alignment.topLeft,
    this.offset = ui.Offset.zero,
    this.collisionBehavior = CollisionBehavior.none,
  });
}

/// The global portal instance for routing overlays.
const overlayPortal = Portal('overlayPortal');

/// Context key used to share viewport constraints with floating overlays.
final overlayViewportConstraintsContext = createContext<BoxConstraints>(
  const BoxConstraints(),
  'OverlayViewportConstraintsContext',
);

/// A system component that manages and coordinates overlay rendering.
class OverlaySystem extends Component {
  /// The child component tree to overlay on top of.
  final Component child;

  /// Creates a new [OverlaySystem] to coordinate overlays.
  const OverlaySystem({super.key, required this.child});

  @override
  get props => (child,);

  @override
  Iterable<Component>? render() {
    final viewportConstraints = useContext(constraintsContext);
    return [
      ContextProvider<BoxConstraints>(
        context: overlayViewportConstraintsContext,
        value: viewportConstraints,
        child: Render(
          child: Unquote(portal: overlayPortal, children: [child]),
          measure: (results) {
            if (results.isEmpty) return const Layout(size: ui.Size.zero);

            final appLayout = results.first;
            final overlayLayouts = results
                .where((r) => r.data is OverlayLayoutData)
                .toList();

            final positionedOverlays = <Layout>[];
            final viewportSize = appLayout.size;

            for (final layout in overlayLayouts) {
              final data = layout.data as OverlayLayoutData;
              final anchorFiber = data.anchorFiber;
              final position = data.position;
              final overlaySize = layout.size;

              double targetX = 0;
              double targetY = 0;

              switch (position) {
                case ViewportPosition(
                  :final alignment,
                  :final offset,
                  :final collisionBehavior,
                ):
                  final targetOffset =
                      alignment.resolve(viewportSize) -
                      alignment.resolve(overlaySize) +
                      offset;
                  targetX = targetOffset.dx;
                  targetY = targetOffset.dy;

                  if (collisionBehavior == CollisionBehavior.shift) {
                    targetX = targetX.clamp(
                      0.0,
                      math.max(0.0, viewportSize.width - overlaySize.width),
                    );
                    targetY = targetY.clamp(
                      0.0,
                      math.max(0.0, viewportSize.height - overlaySize.height),
                    );
                  }

                case AbsolutePosition(
                  :final globalPosition,
                  :final overlayAlignment,
                  :final collisionBehavior,
                ):
                  final overlayPoint = overlayAlignment.resolve(overlaySize);
                  targetX = globalPosition.dx - overlayPoint.dx;
                  targetY = globalPosition.dy - overlayPoint.dy;

                  if (collisionBehavior == CollisionBehavior.shift) {
                    targetX = targetX.clamp(
                      0.0,
                      math.max(0.0, viewportSize.width - overlaySize.width),
                    );
                    targetY = targetY.clamp(
                      0.0,
                      math.max(0.0, viewportSize.height - overlaySize.height),
                    );
                  }

                case AnchoredPosition(
                  :final anchorAlignment,
                  :final overlayAlignment,
                  :final offset,
                  :final collisionBehavior,
                ):
                  final anchorGeom = LayoutTraversal.getGeometry(anchorFiber);
                  final anchorOffset =
                      anchorGeom?.globalOffset ?? ui.Offset.zero;
                  final anchorSize = anchorGeom?.size ?? ui.Size.zero;

                  final anchorPoint =
                      anchorOffset + anchorAlignment.resolve(anchorSize);
                  final overlayPoint = overlayAlignment.resolve(overlaySize);

                  final originalX =
                      anchorPoint.dx - overlayPoint.dx + offset.dx;
                  final originalY =
                      anchorPoint.dy - overlayPoint.dy + offset.dy;

                  targetX = originalX;
                  targetY = originalY;

                  if (collisionBehavior == CollisionBehavior.flip ||
                      collisionBehavior == CollisionBehavior.flipFit) {
                    final offLeft = originalX < 0;
                    final offRight =
                        originalX + overlaySize.width > viewportSize.width;
                    if (offLeft || offRight) {
                      final flippedAnchorAlign = Alignment(
                        1.0 - anchorAlignment.x,
                        anchorAlignment.y,
                      );
                      final flippedOverlayAlign = Alignment(
                        1.0 - overlayAlignment.x,
                        overlayAlignment.y,
                      );
                      final flippedAnchorPt =
                          anchorOffset + flippedAnchorAlign.resolve(anchorSize);
                      final flippedOverlayPt = flippedOverlayAlign.resolve(
                        overlaySize,
                      );
                      final flippedX =
                          flippedAnchorPt.dx - flippedOverlayPt.dx + offset.dx;

                      if (_getVisibleAmount(
                            flippedX,
                            overlaySize.width,
                            viewportSize.width,
                          ) >
                          _getVisibleAmount(
                            originalX,
                            overlaySize.width,
                            viewportSize.width,
                          )) {
                        targetX = flippedX;
                      }
                    }

                    final offTop = originalY < 0;
                    final offBottom =
                        originalY + overlaySize.height > viewportSize.height;
                    if (offTop || offBottom) {
                      final flippedAnchorAlign = Alignment(
                        anchorAlignment.x,
                        1.0 - anchorAlignment.y,
                      );
                      final flippedOverlayAlign = Alignment(
                        overlayAlignment.x,
                        1.0 - overlayAlignment.y,
                      );
                      final flippedAnchorPt =
                          anchorOffset + flippedAnchorAlign.resolve(anchorSize);
                      final flippedOverlayPt = flippedOverlayAlign.resolve(
                        overlaySize,
                      );
                      final flippedY =
                          flippedAnchorPt.dy - flippedOverlayPt.dy + offset.dy;

                      if (_getVisibleAmount(
                            flippedY,
                            overlaySize.height,
                            viewportSize.height,
                          ) >
                          _getVisibleAmount(
                            originalY,
                            overlaySize.height,
                            viewportSize.height,
                          )) {
                        targetY = flippedY;
                      }
                    }
                  }

                  if (collisionBehavior == CollisionBehavior.shift ||
                      collisionBehavior == CollisionBehavior.flipFit) {
                    targetX = targetX.clamp(
                      0.0,
                      math.max(0.0, viewportSize.width - overlaySize.width),
                    );
                    targetY = targetY.clamp(
                      0.0,
                      math.max(0.0, viewportSize.height - overlaySize.height),
                    );
                  }

                case RelativeOffsetPosition(
                  :final localOffset,
                  :final overlayAlignment,
                  :final offset,
                  :final collisionBehavior,
                ):
                  final anchorGeom = LayoutTraversal.getGeometry(anchorFiber);
                  final anchorOffset =
                      anchorGeom?.globalOffset ?? ui.Offset.zero;
                  final anchorPoint = anchorOffset + localOffset;
                  final overlayPoint = overlayAlignment.resolve(overlaySize);

                  targetX = anchorPoint.dx - overlayPoint.dx + offset.dx;
                  targetY = anchorPoint.dy - overlayPoint.dy + offset.dy;

                  if (collisionBehavior == CollisionBehavior.shift) {
                    targetX = targetX.clamp(
                      0.0,
                      math.max(0.0, viewportSize.width - overlaySize.width),
                    );
                    targetY = targetY.clamp(
                      0.0,
                      math.max(0.0, viewportSize.height - overlaySize.height),
                    );
                  }
              }

              positionedOverlays.add(
                layout.copyWith(offset: ui.Offset(targetX, targetY)),
              );
            }

            return Layout(
              size: appLayout.size,
              children: [appLayout, ...positionedOverlays],
            );
          },
        ),
      ),
    ];
  }
}

/// Computes the global offset of the [anchorFiber] within [rootLayout]
/// using stateless geometry traversal. Keep signature for test compatibility.
ui.Offset getAnchorOffset(Layout rootLayout, IFiber anchorFiber) {
  return LayoutTraversal.getGeometry(anchorFiber)?.globalOffset ??
      ui.Offset.zero;
}

double _getVisibleAmount(double pos, double size, double viewportSize) {
  final start = pos.clamp(0.0, viewportSize);
  final end = (pos + size).clamp(0.0, viewportSize);
  return end - start;
}
