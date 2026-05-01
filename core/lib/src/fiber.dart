import 'package:fast_immutable_collections/fast_immutable_collections.dart';

import 'hooks.dart';
import 'component.dart';
import 'builtins.dart';
import 'reconciler.dart';

abstract class IFiber {
  void provide(Context ctx, dynamic value);
  void yeet(dynamic value);
  dynamic gather({bool self = true});
}

/// Represents a unit of work in the fiber tree.
class Fiber implements IFiber, Comparable<Fiber> {
  /// The unique identifier for this fiber.
  final int id;

  /// The component instance associated with this fiber.
  Component component;

  // Creates a new fiber for the given component.
  Fiber({
    required this.id,
    required this.component,
    this.parent,
  })  : depth = (parent?.depth ?? -1) + 1,
        context = parent?.context ?? FiberContext.empty(),
        yeets = parent?.yeets?.fork(id);

  /// The parent fiber in the fiber tree.
  Fiber? parent;

  /// The list of all child fiber in the fiber tree.
  List<Fiber> children = [];

  // --- Continuations ---
  // If this fiber is a reducing boundary (like mapReduce or gather),
  // 'next' points to the continuation fiber that executes AFTER children.
  Fiber? next;

  /// The depth of the fiber in the fiber tree.
  int depth;

  /// Flagged by state updates to queue Reconciler passes
  bool isDirty = false;

  /// List of `HookState` for all positional hooks called during the current render pass.
  List<HookState> hooks = [];

  /// Index to track which positional hook we are processing during render.
  int hookIndex = 0;

  /// Fibers that depend on this fiber (e.g. context consumers).
  final Set<Fiber> dependents = {};

  /// The context visible to this fiber and its children.
  FiberContext context;

  /// Reduction accumlator for upstream data.
  YeetState? yeets;

  /// Evaluates the component and manages the hook lifecycle (initialization and cleanup).
  Iterable<Component>? execute() {
    hookIndex = 0;
    try {
      return component.render();
    } finally {
      // Finalize the execution phase, identifying abandoned hooks from early exits
      // or conditional branches, and correctly runs their destructors/cleanups.
      if (hooks.isNotEmpty && hookIndex < hooks.length) {
        for (int i = hookIndex; i < hooks.length; i++) {
          hooks[i].dispose();
        }
        hooks.length = hookIndex;
      }
    }
  }

  /// Recursively disposes of this fiber and its subtree.
  /// This guarantees all descendant hooks abandon GPU resources,
  /// subscriptions, and active closures securely.
  void dispose() {
    // 1. Teardown all active hooks definitively
    for (final hook in hooks) {
      hook.dispose();
    }
    hooks.clear();

    // 2. Recursively dispose of children
    for (final child in children) {
      child.dispose();
    }
    children.clear();

    // 3. Destroy continuations (reduction boundaries like Gather or Providers)
    next?.dispose();
    next = null;

    // 4. Pop the Yeet stack.
    if (yeets?.scope != null) {
      yeets = yeets!.scope;
    }

    // 5. Prevent zombie executions if this fiber was pending in a dirty queue
    isDirty = false;
  }

  /// Get or create the current hook and advance the hook index.
  HookState get currentHook {
    final int index = hookIndex++;

    if (index < hooks.length) {
      // Reuse the hook object itself to maintain identity for stable setters
      final oldHook = hooks[index];

      return oldHook;
    } else {
      // This is a new positional hook
      final newHook = HookState();
      hooks.add(newHook);
      return newHook;
    }
  }

  /// The index of the fiber in its parent's children list.
  int index = 0;

  /// Compares this fiber to another fiber based on their position in the fiber tree.
  ///
  /// The comparison is done by first aligning the depths of the two fibers and then
  /// walking up the tree until the two fibers are siblings. Then, the two fibers are
  /// compared based on their position in the parent's children list.
  @override
  int compareTo(Fiber other) {
    if (identical(this, other)) return 0;

    // 1. Align depths to find the common horizontal plane
    Fiber curA = this;
    Fiber curB = other;
    while (curA.depth > curB.depth) {
      curA = curA.parent!;
    }
    while (curB.depth > curA.depth) {
      curB = curB.parent!;
    }

    // 2. If one node was an ancestor of the other, the higher depth was the "child"
    if (identical(curA, curB)) {
      return depth < other.depth ? -1 : 1;
    }

    // 3. Walk both up in lock-step until they are siblings (sharing a parent)
    while (!identical(curA.parent, curB.parent)) {
      curA = curA.parent!;
      curB = curB.parent!;
    }

    // 4. Compare the two siblings using the parent's topological order.
    final parent = curA.parent!;
    final indexA = curA == parent.next ? parent.children.length : curA.index;
    final indexB = curB == parent.next ? parent.children.length : curB.index;

    return indexA.compareTo(indexB);
  }

  /// Compares this fiber to another fiber based on their component and depth.
  @override
  bool operator ==(Object other) =>
      identical(this, other) || // Fast check for same memory reference
      other is Fiber &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          depth == other.depth &&
          component == other.component;

  /// Override hashCode to match the equality logic.
  @override
  int get hashCode => Object.hash(id, depth, component);

  void _notifyDependents() {
    for (var dependent in dependents) {
      dependent.markAsDirty();
    }
  }

  @override
  void provide(Context ctx, dynamic value) {
    // 1. Check if we are already the "Owner" of this context in the topology
    if (context.roots[ctx] != this) {
      // 2. We are NOT the owner (First render or topology change).
      // We must FORK to create our own shadowing context.
      // This creates a new Ref object so we don't pollute the parent.
      context = context.fork(this, ctx, value);

      // Since it's a new Ref, we don't need to check for changes yet.
      return;
    }
    // 3. We ARE the owner. It is safe to mutate our own Ref.
    final ref = context.values[ctx]!;
    final lastValue = ref.value;
    if (!identical(lastValue, value) && lastValue != value) {
      ref.value = value;

      // 4. Important: Only notify if the value ACTUALLY changed.
      // This is the O(1) propagation in action.
      _notifyDependents();
    }
  }

  @override
  void yeet(dynamic value) {
    assert(component is Yeet, 'Yeet is only allowed inside Yeet component');

    yeets?.emit(this, value);
  }

  @override
  dynamic gather({bool self = true}) {
    return yeets!.gather(this, self);
  }
}

/// A generic class to hold state for any hook (useState, useEffect, etc.)
class HookState {
  void dispose() {
    if (cleanup is Function) {
      cleanup!();
      cleanup = null;
    }
    memoizedState = null;
    hasPendingEffect = false;
    pendingEffect = null;
  }

  /// The stored value (e.g., current count for useState, or cleanup fn for useEffect)
  dynamic memoizedState = const Object();

  /// Explicit cleanup function.
  /// For useEffect: the return value of the effect.
  /// For useResource: the onDispose callback.
  Function? cleanup;

  /// The dependencies array from the last render (specific to useEffect/useMemo)
  List<Object?>? dependencies;

  /// The new effect function waiting to run (specific to useEffect)
  Function? pendingEffect;

  /// Whether this hook needs to run its effect
  bool hasPendingEffect = false;
}

/// A persistent (copy-on-write) structure holding context values and provider references.
class FiberContext {
  /// The "What": A map of [Context] keys to stable "Ref" objects ([Ref]).
  ///
  /// This map enables **Instant Propagation**. Because the "Ref" is a stable
  /// mutable object shared across the subtree, updates to the provider's value
  /// are immediately visible to all descendants, even those behind memoized
  /// boundaries with stale [FiberContext] instances.
  final IMap<Context, Ref> values;

  /// The "Who": A map of [Context] keys to the [Fiber] that provides it.
  ///
  /// This map defines the **Reactive Topology**. It is used during the
  /// subscription phase of [useContext] to register the consumer as a
  /// dependent of the correct provider fiber.
  final IMap<Context, Fiber> roots;

  const FiberContext._(this.values, this.roots);

  factory FiberContext.empty() =>
      FiberContext._(IMap<Context, Ref>(), IMap<Context, Fiber>());

  /// Creates a new context based on the current one, overriding a specific key
  /// derived from the [providerFiber]'s component.
  FiberContext fork(Fiber providerFiber, Context ctx, dynamic value) {
    return FiberContext._(
      values.add(ctx, Ref(value)),
      roots.add(ctx, providerFiber),
    );
  }
}

class YeetState<T, R> {
  /// The ID of the fiber that originated this reduction scope (the Gather root).
  final int id;

  /// The 'Push' function.
  /// Called by the leaf to yield data. It handles mapping and
  /// local cache storage in [value] and [reduced].
  final void Function(Fiber fiber, dynamic value) emit;

  /// The 'Pull' function.
  /// Called by the Gather root to recursively aggregate the tree.
  final dynamic Function(Fiber fiber, bool self) gather;

  /// The Invalidation Target.
  /// Points to the Continuation Fiber (Fiber.next) that should be
  /// scheduled for re-render when a yeet occurs.
  final Fiber root;

  /// The raw value yielded by this specific fiber (if it is a leaf).
  T? value;

  /// The memoized reduction of this fiber's entire subtree.
  /// If this is non-null, the 'gather' pull can skip this entire branch.
  R? reduced;

  /// The upward link in the invalidation chain.
  /// Points to the YeetState of the immediate parent fiber.
  /// If null, this fiber is the 'ceiling' (the Gather root).
  YeetState? parent;

  /// The Stack Pointer.
  /// Holds the yeet scope that existed BEFORE this one was created.
  /// Used to restore the parent's environment when this Gather is unmounted.
  YeetState<dynamic, dynamic>? scope;

  YeetState({
    required this.id,
    required this.emit,
    required this.gather,
    required this.root,
    this.parent,
    this.scope,
  });

  /// Creates a shallow copy of the state for a child fiber.
  YeetState<T, R> fork(int fiberId) {
    return YeetState(
      id: fiberId,
      emit: emit,
      gather: gather,
      root: root,
      parent: this,
      scope: scope,
    );
  }

  /// Creates a gather function from a [SpatialReducer].
  static dynamic Function(Fiber fiber, bool self) fromReducer<T, R>(
      SpatialReducer<dynamic, dynamic> reducer) {
    dynamic compute(Fiber fiber, bool self) {
      // 1. If we are including ourselves, we can potentially hit the memoized cache.
      if (self && fiber.yeets?.reduced != null) {
        return fiber.yeets!.reduced;
      }

      // 2. Recursively gather children. Children always include themselves
      // in their own sub-reductions to ensure the pull correctly aggregates the tree.
      final childrenResults = fiber.children
          .where((c) => c.yeets != null)
          .map((c) => c.yeets!.gather(c, true))
          .toList();

      // 3. Combine local value (if requested via 'self') with children results.
      final result = reducer(self ? fiber.yeets?.value : null, childrenResults);

      // 4. Memoize the FULL reduction (the one that includes self).
      if (self && fiber.yeets != null) {
        fiber.yeets!.reduced = result;
      }

      return result;
    }

    return compute;
  }

  /// Creates an emit function from a [SpatialEmitter].
  static void Function(Fiber fiber, dynamic value) fromEmitter(
      SpatialEmitter mapper) {
    return (Fiber fiber, dynamic value) {
      final mappedValue = mapper(value);
      if (identical(fiber.yeets!.value, mappedValue)) return;

      fiber.yeets!
        ..value = mappedValue
        ..reduced = null;

      // Invalidate reductions up the yeet chain.
      var parentYeets = fiber.yeets!.parent;
      while (parentYeets != null && parentYeets.reduced != null) {
        parentYeets.reduced = null;
        parentYeets = parentYeets.parent;
      }

      // Mark the continuations for re-render.
      fiber.yeets!.root.markAsDirty();
    };
  }
}
