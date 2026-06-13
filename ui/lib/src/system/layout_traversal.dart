import 'dart:ui' as ui;
import 'package:reactor_core/reactor_core.dart';
import 'package:vector_math/vector_math_64.dart';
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
  /// The absolute global offset of this geometry on the screen viewport.
  final ui.Offset globalOffset;

  /// The physical size (width and height) of this layout boundary.
  final ui.Size size;

  /// The composed 3D transform matrix composition applied to this layout.
  final Matrix4? transform;

  /// Creates a new [LayoutGeometry] representation.
  const LayoutGeometry({
    required this.globalOffset,
    required this.size,
    this.transform,
  });

  ui.Rect get bounds => globalOffset & size;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! LayoutGeometry) return false;
    return other.globalOffset == globalOffset &&
        other.size == size &&
        other.transform == transform;
  }

  @override
  int get hashCode => Object.hash(globalOffset, size, transform);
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

  static bool _isAncestor(IFiber ancestor, IFiber? descendant) {
    IFiber? current = descendant;
    while (current != null) {
      if (current == ancestor) return true;
      if (current is Fiber) {
        current = current.parent;
      } else {
        break;
      }
    }
    return false;
  }

  /// Resolves the list of positioned [Layout] nodes for all layout-producing
  /// fibers from the leaf descendant of [start] up to the root, along with
  /// their registering fibers.
  ///
  /// Since layout-producing components position their children by translating
  /// their layouts during measurement, this method walks down the ancestor
  /// path and retrieves parent-relative offsets from each parent's `children`
  /// list.
  static List<(IFiber, Layout)> getPositionedLayoutPath(IFiber start) {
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

    final List<(IFiber, Layout)> results = [];

    // The root layout has its absolute offset directly in _fiberLayouts.
    final rootFiber = layoutFibers.last;
    var currentPositioned = _fiberLayouts[rootFiber]!;
    results.add((rootFiber, currentPositioned));

    // Traverse downward and lookup each child's layout in the parent's
    // children list.
    for (int i = layoutFibers.length - 2; i >= 0; i--) {
      final fiber = layoutFibers[i];
      Layout? foundChild;
      final parentLayout = currentPositioned;
      final parentChildren = parentLayout.children;
      if (parentChildren != null) {
        for (final child in parentChildren) {
          final childFiber = child.fiber;
          if (childFiber != null &&
              (childFiber == fiber || _isAncestor(fiber, childFiber))) {
            foundChild = child;
            break;
          }
        }
      }

      if (foundChild != null) {
        currentPositioned = foundChild;
      }
      results.add((fiber, currentPositioned));
    }

    return results.reversed.toList();
  }

  /// Walks up the layout tree (Child -> Parent) starting from [start] and
  /// accumulates a value.
  static T foldUp<T>({
    required IFiber start,
    required T initialValue,
    required T Function(T current, Layout layoutNode) combine,
  }) {
    return getPositionedLayoutPath(
      start,
    ).map((p) => p.$2).fold(initialValue, combine);
  }

  /// Walks down the layout tree (Parent -> Child) starting from the root and
  /// accumulates a value.
  static T foldDown<T>({
    required IFiber start,
    required T initialValue,
    required T Function(T current, Layout layoutNode) combine,
  }) {
    return getPositionedLayoutPath(
      start,
    ).reversed.map((p) => p.$2).fold(initialValue, combine);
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

    // Accumulate transforms top-down (root to leaf) and cache visual geometries
    // for all layout-producing fibers along the path.
    final currentM = Matrix4.identity();
    final originM = Matrix4.identity();
    for (final (nodeFiber, node) in path.reversed) {
      currentM.translateByDouble(node.offset.dx, node.offset.dy, 0.0, 1.0);
      originM.translateByDouble(node.offset.dx, node.offset.dy, 0.0, 1.0);
      final t = node.transform;
      if (t != null) {
        currentM.multiply(t);
        if (nodeFiber != fiber && _isAncestor(nodeFiber, fiber)) {
          originM.multiply(t);
        }
      }
      final geom = LayoutGeometry(
        globalOffset: ui.Offset(originM.storage[12], originM.storage[13]),
        size: node.size,
        transform: currentM.clone(),
      );
      cache[nodeFiber] = geom;
    }

    // Resolve geometry for the queried fiber (which might be a logical parent
    // fiber) by finding the highest descendant in the path that is a
    // descendant of or equal to fiber.
    IFiber? targetFiber;
    for (final (nodeFiber, _) in path) {
      if (nodeFiber == fiber || _isAncestor(fiber, nodeFiber)) {
        targetFiber = nodeFiber;
      }
    }

    final leafGeom =
        (targetFiber != null ? cache[targetFiber] : null) ??
        LayoutGeometry(
          globalOffset: ui.Offset(originM.storage[12], originM.storage[13]),
          size: path.first.$2.size,
          transform: currentM.clone(),
        );
    cache[fiber] = leafGeom;
    return leafGeom;
  }
}
