import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';

/// Context key used to lookup the active OverlayRegistry.
final overlayRegistryContext =
    createContext<OverlayRegistry?>(null, 'overlayRegistryContext');

enum CollisionBehavior {
  none,
  shift,
  flip,
  flipFit,
}

sealed class OverlayPosition {
  const OverlayPosition();

  const factory OverlayPosition.viewport({
    Alignment alignment,
    ui.Offset offset,
    CollisionBehavior collisionBehavior,
  }) = ViewportPosition;

  const factory OverlayPosition.absolute({
    required ui.Offset globalPosition,
    Alignment overlayAlignment,
    CollisionBehavior collisionBehavior,
  }) = AbsolutePosition;

  const factory OverlayPosition.anchored({
    Alignment anchorAlignment,
    Alignment overlayAlignment,
    ui.Offset offset,
    CollisionBehavior collisionBehavior,
  }) = AnchoredPosition;

  const factory OverlayPosition.relative({
    required ui.Offset localOffset,
    Alignment overlayAlignment,
    ui.Offset offset,
    CollisionBehavior collisionBehavior,
  }) = RelativeOffsetPosition;
}

class ViewportPosition extends OverlayPosition {
  final Alignment alignment;
  final ui.Offset offset;
  final CollisionBehavior collisionBehavior;

  const ViewportPosition({
    this.alignment = Alignment.center,
    this.offset = ui.Offset.zero,
    this.collisionBehavior = CollisionBehavior.none,
  });
}

class AbsolutePosition extends OverlayPosition {
  final ui.Offset globalPosition;
  final Alignment overlayAlignment;
  final CollisionBehavior collisionBehavior;

  const AbsolutePosition({
    required this.globalPosition,
    this.overlayAlignment = Alignment.topLeft,
    this.collisionBehavior = CollisionBehavior.none,
  });
}

class AnchoredPosition extends OverlayPosition {
  final Alignment anchorAlignment;
  final Alignment overlayAlignment;
  final ui.Offset offset;
  final CollisionBehavior collisionBehavior;

  const AnchoredPosition({
    this.anchorAlignment = Alignment.bottomLeft,
    this.overlayAlignment = Alignment.topLeft,
    this.offset = ui.Offset.zero,
    this.collisionBehavior = CollisionBehavior.none,
  });
}

class RelativeOffsetPosition extends OverlayPosition {
  final ui.Offset localOffset;
  final Alignment overlayAlignment;
  final ui.Offset offset;
  final CollisionBehavior collisionBehavior;

  const RelativeOffsetPosition({
    required this.localOffset,
    this.overlayAlignment = Alignment.topLeft,
    this.offset = ui.Offset.zero,
    this.collisionBehavior = CollisionBehavior.none,
  });
}

/// A component that declaratively spawns an overlay child.
class Overlay extends Component {
  final Component child;
  final OverlayPosition position;

  const Overlay({
    Key? key,
    required this.child,
    this.position = const ViewportPosition(alignment: Alignment.topLeft),
  }) : super(key: key);

  @override
  get props => (child, position);

  @override
  Iterable<Component>? render() {
    final fiber = useFiber() as Fiber;
    final parentFiber = fiber.parent!;
    final registry = useContext(overlayRegistryContext);

    if (registry == null) {
      throw StateError('No OverlaySystem found in the component tree.');
    }

    useResource((dispose) {
      dispose(() {
        registry.remove(fiber);
      });
      return null;
    }, [registry], 'Overlay');

    registry.add(
      fiber,
      OverlayEntry(
        anchorFiber: parentFiber,
        child: child,
        position: position,
      ),
    );

    return null;
  }
}

/// A system component that manages and coordinates overlay rendering.
class OverlaySystem extends Component {
  final Component child;

  const OverlaySystem({
    super.key,
    required this.child,
  });

  @override
  get props => (child,);

  @override
  Iterable<Component>? render() {
    final (entries, setEntries) = useState<List<OverlayEntry>>([]);

    final registry = useResource(
      (dispose) => OverlayRegistry(setEntries),
      [],
      'OverlaySystemRegistry',
    );

    return [
      ContextProvider<OverlayRegistry?>(
        context: overlayRegistryContext,
        value: registry,
        child: _OverlayCoordinator(
          app: child,
          entries: entries,
        ),
      ),
    ];
  }
}

/// An internal entry representing an active overlay child paired with the
/// fiber reference of its trigger/anchor.
class OverlayEntry {
  final IFiber anchorFiber;
  final Component child;
  final OverlayPosition position;

  const OverlayEntry({
    required this.anchorFiber,
    required this.child,
    this.position = const ViewportPosition(alignment: Alignment.topLeft),
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OverlayEntry &&
          anchorFiber == other.anchorFiber &&
          child == other.child &&
          position == other.position;

  @override
  int get hashCode => Object.hash(anchorFiber, child, position);
}

/// The registry manager that holds the state of active overlays.
class OverlayRegistry {
  final Map<IFiber, OverlayEntry> _map = {};
  final void Function(List<OverlayEntry>) _onChanged;

  OverlayRegistry(this._onChanged);

  void add(IFiber fiber, OverlayEntry entry) {
    if (_map[fiber] != entry) {
      _map[fiber] = entry;
      _onChanged(_map.values.toList());
    }
  }

  void remove(IFiber fiber) {
    if (_map.containsKey(fiber)) {
      _map.remove(fiber);
      _onChanged(_map.values.toList());
    }
  }
}

class AnchorGeometry {
  final ui.Offset globalOffset;
  final ui.Size size;

  const AnchorGeometry({
    required this.globalOffset,
    required this.size,
  });
}

/// A global cache using Expando to map a Layout tree to its computed fiber
/// offsets and sizes.
final layoutOffsetsCache = Expando<Map<IFiber, AnchorGeometry>>();

/// Retrieves or computes the mapping of fibers to their global geometry within
/// [rootLayout].
Map<IFiber, AnchorGeometry> _getOrComputeOffsets(Layout rootLayout) {
  final cached = layoutOffsetsCache[rootLayout];
  if (cached != null) {
    return cached;
  }

  final anchorOffsets = <IFiber, AnchorGeometry>{};
  void walk(Layout node, ui.Offset accumulatedOffset) {
    final globalOffset = accumulatedOffset + node.offset;
    final fiber = node.fiber;

    if (fiber != null) {
      bubbleFiber(fiber, (current) {
        if (anchorOffsets.containsKey(current)) {
          // Stop bubbling when we hit an already-mapped ancestor
          return false;
        }
        anchorOffsets[current] = AnchorGeometry(
          globalOffset: globalOffset,
          size: node.size,
        );
        return true;
      });
    }

    final children = node.children;
    if (children != null) {
      for (final child in children) {
        walk(child, globalOffset);
      }
    }
  }

  walk(rootLayout, ui.Offset.zero);
  layoutOffsetsCache[rootLayout] = anchorOffsets;
  return anchorOffsets;
}

/// Computes the global offset of the [anchorFiber] within [rootLayout]
/// using a single top-down layout tree walk with upward fiber propagation.
ui.Offset getAnchorOffset(Layout rootLayout, IFiber anchorFiber) {
  final anchorOffsets = _getOrComputeOffsets(rootLayout);
  return anchorOffsets[anchorFiber]?.globalOffset ?? ui.Offset.zero;
}

double _getVisibleAmount(double pos, double size, double viewportSize) {
  final start = pos.clamp(0.0, viewportSize);
  final end = (pos + size).clamp(0.0, viewportSize);
  return end - start;
}

/// Coordinates layout positioning for the application and all active overlays.
class _OverlayCoordinator extends Component {
  final Component app;
  final List<OverlayEntry> entries;

  const _OverlayCoordinator({
    required this.app,
    required this.entries,
  });

  @override
  get props => (app, entries);

  @override
  Iterable<Component>? render() {
    return [
      Render(
        child: _OverlayGroup(
          app: app,
          entries: entries,
        ),
        measure: (results) {
          if (results.isEmpty) return const Layout(size: ui.Size.zero);

          final appLayout = results.first;
          final overlayLayouts = results.skip(1).toList();

          final positionedOverlays = <Layout>[];
          if (overlayLayouts.isNotEmpty) {
            final anchorOffsets = _getOrComputeOffsets(appLayout);
            final viewportSize = appLayout.size;

            for (int i = 0; i < overlayLayouts.length; i++) {
              final entry = entries[i];
              final layout = overlayLayouts[i];
              final overlaySize = layout.size;
              final position = entry.position;

              double targetX = 0;
              double targetY = 0;

              switch (position) {
                case ViewportPosition(
                    :final alignment,
                    :final offset,
                    :final collisionBehavior
                  ):
                  final targetOffset = alignment.resolve(viewportSize) -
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
                    :final collisionBehavior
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
                  final anchorGeom = anchorOffsets[entry.anchorFiber];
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
                      final flippedAnchorAlign =
                          Alignment(1.0 - anchorAlignment.x, anchorAlignment.y);
                      final flippedOverlayAlign = Alignment(
                          1.0 - overlayAlignment.x, overlayAlignment.y);
                      final flippedAnchorPt =
                          anchorOffset + flippedAnchorAlign.resolve(anchorSize);
                      final flippedOverlayPt =
                          flippedOverlayAlign.resolve(overlaySize);
                      final flippedX =
                          flippedAnchorPt.dx - flippedOverlayPt.dx + offset.dx;

                      if (_getVisibleAmount(
                              flippedX, overlaySize.width, viewportSize.width) >
                          _getVisibleAmount(originalX, overlaySize.width,
                              viewportSize.width)) {
                        targetX = flippedX;
                      }
                    }

                    final offTop = originalY < 0;
                    final offBottom =
                        originalY + overlaySize.height > viewportSize.height;
                    if (offTop || offBottom) {
                      final flippedAnchorAlign =
                          Alignment(anchorAlignment.x, 1.0 - anchorAlignment.y);
                      final flippedOverlayAlign = Alignment(
                          overlayAlignment.x, 1.0 - overlayAlignment.y);
                      final flippedAnchorPt =
                          anchorOffset + flippedAnchorAlign.resolve(anchorSize);
                      final flippedOverlayPt =
                          flippedOverlayAlign.resolve(overlaySize);
                      final flippedY =
                          flippedAnchorPt.dy - flippedOverlayPt.dy + offset.dy;

                      if (_getVisibleAmount(flippedY, overlaySize.height,
                              viewportSize.height) >
                          _getVisibleAmount(originalY, overlaySize.height,
                              viewportSize.height)) {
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
                  final anchorGeom = anchorOffsets[entry.anchorFiber];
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
          }

          return Layout(
            size: appLayout.size,
            children: [
              appLayout,
              ...positionedOverlays,
            ],
          );
        },
      ),
    ];
  }
}

/// Renders the app subtree and active overlays side-by-side.
class _OverlayGroup extends Component {
  final Component app;
  final List<OverlayEntry> entries;

  const _OverlayGroup({
    required this.app,
    required this.entries,
  });

  @override
  get props => (app, entries);

  @override
  Iterable<Component>? render() {
    final parentConstraints = useContext(constraintsContext);
    final looseConstraints = parentConstraints.loosen();

    return [
      app,
      ...entries.map(
        (entry) => ContextProvider<BoxConstraints>(
          context: constraintsContext,
          value: looseConstraints,
          child: entry.child,
        ),
      ),
    ];
  }
}
