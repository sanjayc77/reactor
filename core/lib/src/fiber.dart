import 'component.dart';
import 'builtins.dart';
import 'reconciler.dart';

/// An interface representing a reactive fiber node in the component tree.
abstract class IFiber {
  /// The unique identifier of this fiber.
  int get id;

  /// The component instance associated with this fiber.
  Component get component;

  /// Injects or updates a context value for this fiber's subtree.
  void provide(Context ctx, dynamic value);

  /// Yields a value upwards to the nearest matching spatial boundary.
  void yeet(dynamic value);

  /// Gathers spatial reductions yielded by descendant fibers.
  dynamic gather({bool self = true});
}

/// Represents a unit of work in the fiber tree.
class Fiber implements IFiber, Comparable<Fiber> {
  /// The unique identifier for this fiber.
  @override
  final int id;

  /// The component instance associated with this fiber.
  @override
  Component component;

  /// The owning reconciler of this fiber tree.
  final Reconciler reconciler;

  /// Creates a new [Fiber] associated with the given [component].
  Fiber({
    required this.id,
    required this.component,
    required this.reconciler,
    this.parent,
    YeetState? yeets,
  }) : depth = (parent?.depth ?? -1) + 1,
       context = parent?.context ?? const FiberContext.empty(),
       yeets = yeets ?? parent?.yeets?.fork();

  /// The parent fiber in the fiber tree.
  Fiber? parent;

  /// The list of all child fiber in the fiber tree.
  List<Fiber> children = [];

  // --- Continuations ---
  // If this fiber is a reducing boundary (like mapReduce or gather),
  // 'next' points to the continuation fiber that executes AFTER children.
  /// Points to the continuation fiber (e.g., for [Gather] boundaries) that
  /// executes after children.
  Fiber? next;

  /// The depth of the fiber in the fiber tree.
  int depth;

  /// Flagged by state updates to queue Reconciler passes.
  bool isDirty = true;

  /// List of `HookState` for all positional hooks called during the current
  /// render pass.
  List<HookState> hooks = [];

  /// Index to track which positional hook we are processing during render.
  int hookIndex = 0;

  /// Fibers that depend on this fiber (e.g. context consumers).
  final Set<Fiber> dependents = {};

  /// The context visible to this fiber and its children.
  FiberContext context;

  /// Reduction accumlator for upstream data.
  YeetState? yeets;

  /// Evaluates the component and manages the hook lifecycle (initialization and
  /// cleanup).
  Iterable<Component>? execute() {
    hookIndex = 0;
    try {
      return component.render();
    } finally {
      // Finalize the execution phase, identifying abandoned hooks from early
      // exits or conditional branches, and correctly runs their destructors/
      // cleanups.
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
    // 0. Clear spatial reduction value and invalidate ancestry if this fiber
    // had yielded a value.
    final y = yeets;
    if (y != null && y.value != null) {
      y.value = null;
      y.invalidate();
    }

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

    // 4. Prevent zombie executions if this fiber was pending in a dirty queue
    isDirty = false;
  }

  /// Schedules this fiber for a reconciliation update.
  void markAsDirty({bool force = false}) {
    reconciler.scheduleUpdate(this, force: force);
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

  /// Compares this fiber to another fiber based on their position in the tree.
  ///
  /// The comparison is done by first aligning the depths of the two fibers and
  /// then walking up the tree until the two fibers are siblings. Then, the two
  /// fibers are compared based on their position in the parent's children list.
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

    // 2. If one node was an ancestor of the other, the higher depth was the
    // "child".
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
    // If this fiber is not in a yeet scope, there's nothing to gather.
    // We use a local variable 'y' to allow Dart's type promotion for
    // null-safety, as fields cannot be promoted directly.
    final y = yeets;
    if (y == null) return null;
    return y.gather(this, self, y);
  }

  /// Returns a JSON-serializable map of this fiber's debug information.
  Map<String, dynamic> toDebugJSON() {
    return {
      'id': id,
      'depth': depth,
      'isDirty': isDirty,
      'component': component.toDebugJSON(),
      'parentId': parent?.id,
      'children': children.map((c) => c.id).toList(),
      'nextId': next?.id,
      'hooks': hooks.toString(),
      'context': context.toString(),
      'yeets': yeets.toString(),
    };
  }
}

/// A generic class to hold state for any hook (useState, useEffect, etc.)
class HookState {
  /// The type of hook (e.g. 'useState', 'useEffect') for debug inspection.
  String? debugType;

  /// Disposes of the resources held by this hook state.
  void dispose() {
    if (cleanup is Function) {
      cleanup!();
      cleanup = null;
    }
    memoizedState = null;
    hasPendingEffect = false;
    pendingEffect = null;
    debugType = null;
  }

  /// The stored value (e.g., current count for useState, or cleanup fn for
  /// useEffect).
  dynamic memoizedState = const Object();

  /// Explicit cleanup function.
  /// For useEffect: the return value of the effect.
  /// For useResource: the onDispose callback.
  Function? cleanup;

  /// The dependencies from the last render (List for useEffect/useMemo, Object for useOne/useVersion)
  dynamic dependencies;

  /// The new effect function waiting to run (specific to useEffect)
  Function? pendingEffect;

  /// Whether this hook needs to run its effect
  bool hasPendingEffect = false;

  @override
  String toString() {
    final typeStr = debugType == null ? 'null' : '"$debugType"';
    return '{"type": $typeStr, '
        '"value": "${memoizedState.toString()}"}';
  }
}

/// A persistent structure holding context values and provider references
/// represented as a linked list (Prototype-Chain).
class FiberContext {
  final FiberContext? _parent;
  final Context? _key;
  final Ref? _value;
  final Fiber? _root;

  const FiberContext._(this._parent, this._key, this._value, this._root);

  /// Creates an empty, root [FiberContext] with no inherited providers.
  const FiberContext.empty() : this._(null, null, null, null);

  /// Creates a new context based on the current one, overriding a specific key
  /// derived from the [providerFiber]'s component.
  FiberContext fork(Fiber providerFiber, Context ctx, dynamic value) {
    return FiberContext._(this, ctx, Ref(value), providerFiber);
  }

  /// Looks up the stable "Ref" object for a given [Context] by walking up the
  /// chain.
  Ref? lookupRef(Context ctx) {
    FiberContext? current = this;
    while (current != null) {
      if (current._key == ctx) return current._value;
      current = current._parent;
    }
    return null;
  }

  /// Looks up the provider [Fiber] for a given [Context] by walking up the
  /// chain.
  Fiber? lookupRoot(Context ctx) {
    FiberContext? current = this;
    while (current != null) {
      if (current._key == ctx) return current._root;
      current = current._parent;
    }
    return null;
  }

  /// Compat view for looking up values with `context.values[ctx]`.
  ContextValuesView get values => ContextValuesView(this);

  /// Compat view for looking up roots with `context.roots[ctx]`.
  ContextRootsView get roots => ContextRootsView(this);

  @override
  String toString() {
    final List<String> entries = [];
    FiberContext? current = this;
    final Set<String> seen = {};
    while (current != null) {
      if (current._key != null && current._value != null) {
        final name =
            current._key.debugName ?? current._key.runtimeType.toString();
        if (seen.add(name)) {
          final val = current._value.value.toString();
          final escapedVal = val.replaceAll('"', '\\"');
          entries.add('"$name": "$escapedVal"');
        }
      }
      current = current._parent;
    }
    return '{${entries.join(', ')}}';
  }
}

/// A lightweight, compatibility map-like interface for looking up Ref values.
class ContextValuesView {
  final FiberContext _context;

  /// Creates a new [ContextValuesView] wrapping the given [_context].
  const ContextValuesView(this._context);

  /// Retrieves the stable [Ref] for the given [ctx].
  Ref? operator [](Context ctx) => _context.lookupRef(ctx);
}

/// A lightweight, compatibility map-like interface for looking up provider
/// Fibers.
class ContextRootsView {
  final FiberContext _context;

  /// Creates a new [ContextRootsView] wrapping the given [_context].
  const ContextRootsView(this._context);

  /// Retrieves the provider [Fiber] for the given [ctx].
  Fiber? operator [](Context ctx) => _context.lookupRoot(ctx);
}

/// Represents the spatial reduction state for bubbling yielded values.
class YeetState<T, R> {
  /// The ID of the scope (the Gather fiber's ID).
  final int id;

  /// Local value yielded by the fiber this state belongs to.
  T? value;

  /// Memoized reduction result for the subtree rooted at this state's fiber.
  R? reduced;

  /// Upward emission function.
  final void Function(Fiber fiber, T value) emit;

  /// The root fiber of this reduction scope (usually a Resume fiber).
  final Fiber root;

  /// The reduction walk logic.
  final R Function(Fiber fiber, bool self, YeetState<T, R> scope) gather;

  /// The nearest parent scope (for bubbling).
  final YeetState? parent;

  /// Creates a new [YeetState] instance with the given configuration.
  YeetState({
    required this.id,
    required this.emit,
    required this.root,
    required this.gather,
    this.parent,
  });

  /// Creates a shallow copy of the state for a child fiber, preserving the
  /// scope ID.
  YeetState<T, R> fork() {
    return YeetState(
      id: id,
      emit: emit,
      root: root,
      gather: gather,
      parent: this, // Ancestry for invalidation
    );
  }

  /// Invalidates this state's cached reduction and bubbles the invalidation
  /// up the parent scopes chain. If the continuation root is still active
  /// (meaning the parent Gather is not currently being disposed), it marks
  /// the continuation root dirty so the next reconciliation pass re-gathers
  /// and updates the layout.
  void invalidate() {
    reduced = null;
    var p = parent;
    while (p != null) {
      p.reduced = null;
      p = p.parent;
    }

    // When the parent Gather component is being disposed, it sets its `next`
    // pointer (the continuation root) to null, and then recursively disposes
    // its children. If a child is being unmounted as part of this recursive
    // disposal of the entire Gather subtree, the continuation (root) is
    // already unmounted and we must NOT schedule it for re-render, as that
    // would trigger a zombie execution on a disposed component.
    //
    // Checking parent?.next == root guarantees that we only schedule the
    // continuation root if the parent Gather is still active and mounted.
    if (root.parent?.next == root) {
      root.markAsDirty();
    }
  }

  /// A helper to perform a standard recursive tree-walking reduction.
  static R fromReducer<T, R>(
    Fiber fiber,
    bool self,
    YeetState<T, R> scope,
    R Function(T? local, List<R> children) reducer,
  ) {
    // 1. Fast path pruning: If this subtree belongs to a different scope
    // (or none), we prune its children (which cannot belong to scope.id)
    // but we must still process its continuation (which inherits the outer
    // scope).
    if (fiber.yeets?.id != scope.id) {
      if (fiber.next != null) {
        return reducer(null, [fromReducer(fiber.next!, true, scope, reducer)]);
      }
      return reducer(null, const []);
    }

    // 2. Memoization check (only if we belong to this scope)
    if (self && fiber.yeets!.reduced != null) {
      return fiber.yeets!.reduced as R;
    }

    // 3. Recursively gather children and continuation
    final List<R> results;
    if (fiber.children.isEmpty && fiber.next == null) {
      results = const [];
    } else {
      results = <R>[];
      for (final child in fiber.children) {
        results.add(fromReducer(child, true, scope, reducer));
      }
      if (fiber.next != null) {
        results.add(fromReducer(fiber.next!, true, scope, reducer));
      }
    }

    // 4. Combine local value
    final local = self ? (fiber.yeets!.value as T?) : null;
    final result = reducer(local, results);

    // 5. Memoize the result
    if (self) {
      fiber.yeets!.reduced = result;
    }

    return result;
  }

  /// Creates an emit function that handles value mapping and invalidation.
  static void Function(Fiber fiber, T value) fromEmitter<T, R>(
    T Function(dynamic) mapper,
  ) {
    return (Fiber fiber, T value) {
      final mappedValue = mapper(value);
      final yeets = fiber.yeets;
      if (yeets == null) return;

      if (identical(yeets.value, mappedValue) || yeets.value == mappedValue) {
        return;
      }

      yeets.value = mappedValue;
      yeets.invalidate();
    };
  }

  @override
  String toString() {
    final valStr = value == null
        ? 'null'
        : '"${value.toString().replaceAll('"', '\\"')}"';
    final reducedStr = reduced == null
        ? 'null'
        : '"${reduced.toString().replaceAll('"', '\\"')}"';
    return '{"id": $id, "value": $valStr, "reduced": $reducedStr}';
  }
}
