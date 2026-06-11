import 'dart:ui' as ui;
import 'package:reactor_core/reactor_core.dart';
import '../builtins.dart';

/// A global map linking active fibers to their current Layout nodes.
final _fiberLayouts = Expando<Layout>();

/// A global cache mapping root layouts to maps of computed layout geometries.
final _geometryCaches = Expando<Map<IFiber, LayoutGeometry>>();

/// Registers a layout node for a fiber. This is a pure O(1) registration
/// assignment, avoiding redundant and expensive recursive walks.
void registerLayout(IFiber fiber, Layout layout) {
  _fiberLayouts[fiber] = layout;
}

/// A representation of the computed global offset and visual size for a
/// component/fiber.
class LayoutGeometry {
  final ui.Offset globalOffset;
  final ui.Size size;

  const LayoutGeometry({required this.globalOffset, required this.size});

  ui.Rect get bounds => globalOffset & size;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! LayoutGeometry) return false;
    return other.globalOffset == globalOffset && other.size == size;
  }

  @override
  int get hashCode => Object.hash(globalOffset, size);
}

/// Stateless utility class for traversing and folding properties along a
/// fiber's layout path.
class LayoutTraversal {
  static IFiber? _findDescendantWithLayout(IFiber fiber) {
    if (_fiberLayouts[fiber] != null) {
      return fiber;
    }
    if (fiber is Fiber) {
      for (final child in fiber.children) {
        final found = _findDescendantWithLayout(child);
        if (found != null) {
          return found;
        }
      }
    }
    return null;
  }

  /// Resolves the list of positioned [Layout] nodes for all layout-producing
  /// fibers from the leaf descendant of [start] up to the root.
  ///
  /// Since layout-producing components position their children by translating
  /// their layouts during measurement, this method walks down the ancestor path
  /// and retrieves parent-relative offsets from each parent's `children` list.
  static List<Layout> getPositionedLayoutPath(IFiber start) {
    final representative = _findDescendantWithLayout(start);
    if (representative == null) return const [];

    final fiberPath = <IFiber>[];
    bubbleFiber(representative, (current) {
      fiberPath.add(current);
      return true;
    });

    // Filter to layout-producing fibers
    final List<IFiber> layoutFibers = [];
    for (final f in fiberPath) {
      if (_fiberLayouts[f] != null) {
        layoutFibers.add(f);
      }
    }

    if (layoutFibers.isEmpty) return const [];

    final List<Layout> positionedLayouts = [];

    // The root layout has its absolute offset directly in _fiberLayouts.
    final rootFiber = layoutFibers.last;
    var currentPositioned = _fiberLayouts[rootFiber]!;
    positionedLayouts.add(currentPositioned);

    // Traverse downward and lookup each child's layout in the parent's
    // children list.
    for (int i = layoutFibers.length - 2; i >= 0; i--) {
      final fiber = layoutFibers[i];
      Layout? foundChild;
      final parentLayout = currentPositioned;
      final parentChildren = parentLayout.children;
      if (parentChildren != null) {
        for (final child in parentChildren) {
          if (child.fiber == fiber) {
            foundChild = child;
            break;
          }
        }
      }

      if (foundChild != null) {
        currentPositioned = foundChild;
        positionedLayouts.add(currentPositioned);
      }
      // If foundChild is null, then the parent layout is a copy-modification
      // of the child layout (meaning they represent the same physical layout
      // node). We prune the duplicate child layout by reusing the parent
      // layout's geometry.
    }

    return positionedLayouts.reversed.toList();
  }

  /// Walks up the layout tree (Child -> Parent) starting from [start] and
  /// accumulates a value.
  static T foldUp<T>({
    required IFiber start,
    required T initialValue,
    required T Function(T current, Layout layoutNode) combine,
  }) {
    return getPositionedLayoutPath(start).fold(initialValue, combine);
  }

  /// Walks down the layout tree (Parent -> Child) starting from the root and
  /// accumulates a value.
  static T foldDown<T>({
    required IFiber start,
    required T initialValue,
    required T Function(T current, Layout layoutNode) combine,
  }) {
    return getPositionedLayoutPath(start).reversed.fold(initialValue, combine);
  }

  static Layout? _getRootLayout(IFiber start) {
    IFiber? current = start;
    Layout? rootLayout;
    while (current != null) {
      final layout = _fiberLayouts[current];
      if (layout != null) {
        rootLayout = layout;
      }
      if (current is Fiber) {
        current = current.parent;
      } else {
        break;
      }
    }
    return rootLayout;
  }

  /// Resolves the absolute visual geometry (global offset and size) for the
  /// given [fiber].
  ///
  /// **Lifecycle Constraints:**
  /// Querying geometry requires layout calculations for the target subtree to
  /// be finalized and registered. As a result, calling [getGeometry] during a
  /// component's build/render phase is illegal and will throw an [AssertionError].
  ///
  /// Calling [getGeometry] is permitted and safe inside:
  /// * **Effects (`useEffect`):** Executed after the reconciliation phase
  ///   is complete.
  /// * **Event Handlers:** Triggered post-render during interactive loops.
  /// * **Post-Frame Callbacks (`addPostFrameCallback`):** Executed by the Host
  ///   after the entire view frame's layout pass is finished.
  /// * **Layout Measurement Callbacks (`Render.measure`):** Run inside `Resume`
  ///   continuations (such as overlay positioning coordinators) after
  ///   descendant subtrees have completed layout reduction for the current
  ///   frame.
  static LayoutGeometry? getGeometry(IFiber fiber) {
    assert(() {
      final currentReconciler = Reconciler.current;
      if (currentReconciler != null) {
        Fiber? activeFiber;
        try {
          activeFiber = currentReconciler.currentFiber;
        } catch (_) {
          // No active component render execution.
        }
        if (activeFiber != null && activeFiber.component is! Resume) {
          throw AssertionError(
            'LayoutTraversal.getGeometry() cannot be called during a '
            'component\'s build/render phase. Query geometry only inside '
            'effects, event handlers, post-frame callbacks, or layout '
            'measurement callbacks.',
          );
        }
      }
      return true;
    }());

    // 1. Fast-path: check cache hit without allocating the path.
    final rootLayout = _getRootLayout(fiber);
    if (rootLayout == null) return null;

    var cache = _geometryCaches[rootLayout];
    if (cache == null) {
      cache = <IFiber, LayoutGeometry>{};
      _geometryCaches[rootLayout] = cache;
    }

    final cached = cache[fiber];
    if (cached != null) {
      return cached;
    }

    // 2. Slow-path: compute the path and calculate layout geometries.
    final path = getPositionedLayoutPath(fiber);
    if (path.isEmpty) return null;

    // Accumulate offsets top-down (root to leaf) and cache visual geometries
    // for all layout-producing fibers along the path.
    ui.Offset currentOffset = ui.Offset.zero;
    for (final node in path.reversed) {
      currentOffset += node.offset;
      final geom = LayoutGeometry(
        globalOffset: currentOffset,
        size: node.size,
      );
      final nodeFiber = node.fiber;
      if (nodeFiber != null) {
        cache[nodeFiber] = geom;
      }
    }

    // Also cache under the queried fiber (which might be a logical parent
    // fiber).
    final leafGeom = LayoutGeometry(
      globalOffset: currentOffset,
      size: path.first.size,
    );
    cache[fiber] = leafGeom;
    return leafGeom;
  }
}
