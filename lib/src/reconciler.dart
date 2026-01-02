import 'component.dart';
import 'context.dart';
import 'hooks.dart';

/// Renders a [Component] tree to the host environment.
///
/// This is the entry point for mounting a Reactor application.
/// Each call to [render] creates a new [Reconciler] instance, effectively
/// starting a new, independent component tree.
///
/// Example:
/// ```dart
/// class MyApp extends Component {
///   const MyApp();
///
///   @override
///   Iterable<Component>? render() {
///     // Returns a Component describing this component's output
///     return const Text('Hello World');
///   }
/// }
///
/// void main() {
///   render(const MyApp());
/// }
/// ```
void render(Component rootComponent) {
  Reconciler().reconcile(rootComponent);
}

/// Represents a unit of work in the fiber tree.
class Fiber {
  // Creates a new fiber for the given component.
  Fiber(this.component);

  /// The component instance associated with this fiber.
  Component component;

  /// The parent fiber in the fiber tree.
  Fiber? parent;

  /// The child fiber in the fiber tree.
  Fiber? child;

  /// The sibling fiber in the fiber tree.
  Fiber? sibling;

  /// The alternate fiber in the fiber tree (used for reconciliation).
  Fiber? alternate;

  /// The effect to be applied to the fiber during commit.
  EffectTag? effectTag;

  /// List of effects (deletions) to process for children.
  List<Fiber>? deletions;

  /// Map of hook identities (int for positional, Object for keyed) to their state.
  Map<Object, HookState> hooks = {};

  /// Set of hook identities that were claimed DURING the current render pass.
  Set<Object> claimedHooks = {};

  /// Index to track which positional hook we are processing during render.
  int hookIndex = 0;

  /// The context visible to this fiber and its children.
  FiberContext context = FiberContext.empty();

  /// Optimization: If true, this fiber must render even if props match.
  bool forceUpdate = false;

  /// Optimization: If true, a descendant of this fiber requires an update.
  /// This is used to skip traversal of subtrees that don't need updates.
  bool hasChildWork = false;
}

class Reconciler {
  Fiber? _wipRoot;
  Fiber? _currentRoot;
  Fiber? _nextUnitOfWork;

  Fiber? _currentlyRenderingFiber;

  // Centralized Dependency Tracking
  final Map<Fiber, Set<Fiber>> _dependencies = {}; // Provider -> Consumers
  final Map<Fiber, Set<Fiber>> _precedents = {}; // Consumer -> Providers

  Reconciler();

  /// The currently active reconciler (processing a component render).
  /// Hooks use this to find the correct instance.
  static Reconciler? current;

  void reconcile(Component? rootComponent) {
    if (rootComponent == null) {
      return;
    }

    Reconciler.current = this;

    _wipRoot = Fiber(rootComponent);

    if (_currentRoot != null) {
      if (_currentRoot!.component.runtimeType ==
          _wipRoot!.component.runtimeType) {
        _wipRoot!.alternate = _currentRoot;
        _wipRoot!.effectTag = EffectTag.update;
      } else {
        _wipRoot!.effectTag = EffectTag.placement;
        _wipRoot!.deletions = [_currentRoot!];
      }
    } else {
      _wipRoot!.effectTag = EffectTag.placement;
    }

    _nextUnitOfWork = _wipRoot;

    _workLoop();

    // Reset the current reconciler instance.
    Reconciler.current = null;
  }

  /// The main work loop that processes units of work until the work is complete.
  /// It then triggers the commit phase if the render is finished.
  void _workLoop() {
    while (_nextUnitOfWork != null) {
      _nextUnitOfWork = _performUnitOfWork(_nextUnitOfWork!);
    }

    if (_wipRoot != null) {
      _commitRoot();
    }
  }

  /// Performs a unit of work for the given [fiber].
  /// It returns the next unit of work (child, sibling, or parent) to process.
  Fiber? _performUnitOfWork(Fiber fiber) {
    // Clear dependencies for the alternate fiber (if it exists)
    // to prevent memory leaks and double-subscriptions.
    // The previous render's fiber is no longer the active consumer.
    if (fiber.alternate != null) {
      _clearDependencies(fiber.alternate!);
    }

    // PERFORMANCE OPTIMIZATION: Bailout Mechanism
    // The goal is to skip the expensive render() and reconciliation steps for subtrees
    // that have not changed. This is achieved by checking:
    // 1. Referential Equality: If the component instance is identical to the previous render,
    //    it means props haven't changed (assuming immutable props).
    // 2. Local State: If this component didn't schedule a forced update (setState).
    // 3. Descendant Work: If no child component requested an update (e.g. context consumer).
    //
    // If all conditions are met, we can safely skip processing this node.
    if (fiber.alternate != null &&
        identical(fiber.component, fiber.alternate!.component) &&
        !fiber.alternate!.forceUpdate) {
      final bool fullBailout = !fiber.alternate!.hasChildWork;

      if (fullBailout) {
        // Full Bailout: The entire subtree needs no work.
        // We reuse the entire child fiber chain from the alternate (previous) tree.
        // This effectively prunes the recursion, as we won't return a child to process.
        fiber.child = fiber.alternate!.child;
      } else {
        // Partial Bailout: This component's configuration is stable (referential equality held),
        // so we skip invoking `render()`. However, a descendant has scheduled an update
        // (marked via hasChildWork). We must traverse down to find and update that descendant.
        //
        // We clone the existing child fibers to create a new tree path consistent with the
        // work-in-progress tree, allowing us to continue traversal. We also ensure that
        // current context is correctly propagated to the cloned children.
        final FiberContext childContext = _resolveContext(fiber);

        _cloneChildFibers(fiber, fiber.alternate!.child, childContext);

        // Continue traversal to child
        return fiber.child;
      }
    } else {
      // STANDARD RENDER FLOW

      // Determine the context that this fiber's children should see.
      final FiberContext childContext = _resolveContext(fiber);

      // If this component is a ContextProvider and its value has changed,
      // we must propagate the update to all subscribed consumers.
      if (fiber.component is ContextProvider) {
        final provider = fiber.component as ContextProvider;
        final oldProvider = fiber.alternate?.component as ContextProvider?;

        if (oldProvider != null && provider.value != oldProvider.value) {
          _notifyContextSubscribers(fiber.alternate!);
        }
      }

      // 1. Render: Execute the component's render method to obtain the new child configuration.
      _currentlyRenderingFiber = fiber;
      fiber.hookIndex = 0;
      fiber.claimedHooks.clear();
      Iterable<Component>? children = fiber.component.render();
      _currentlyRenderingFiber = null;

      // 2. Trailing Hook Cleanup
      // If the component returned early or skipped some hooks that existed previously,
      // we must run cleanup for those "unclaimed" hook slots.
      _cleanupUnclaimedHooks(fiber);

      // 3. Reconcile: Compare new children with old fibers to update the tree.
      _reconcileChildren(fiber, children ?? const [], childContext);

      // 3. Continue Traversal
      if (fiber.child != null) {
        return fiber.child;
      }
    }

    Fiber? nextFiber = fiber;
    while (nextFiber != null) {
      if (nextFiber.sibling != null) {
        return nextFiber.sibling;
      }
      nextFiber = nextFiber.parent;
    }
    return null;
  }

  /// Reconciles the children of [wipFiber] with the [newComponents].
  /// This process assumes a list reconciliation strategy.
  void _reconcileChildren(Fiber wipFiber, Iterable<Component> newComponents,
      FiberContext childContext) {
    Fiber? oldFiber = wipFiber.alternate?.child;
    Fiber? prevSibling;

    int index = 0;

    // Simple Loop for list reconciliation
    while (index < newComponents.length || oldFiber != null) {
      Component? component;
      if (index < newComponents.length) {
        component = newComponents.elementAt(index);
      }

      Fiber? newFiber;

      final bool sameType = oldFiber != null &&
          component != null &&
          oldFiber.component.runtimeType == component.runtimeType;

      if (sameType) {
        // Update existing fiber
        // We reuse the fiber and just update the component (which holds the new props)
        newFiber = Fiber(component)
          ..context = childContext // Propagate context
          ..parent = wipFiber
          ..alternate = oldFiber
          ..effectTag = EffectTag.update;
      } else {
        if (component != null) {
          // Create new fiber
          newFiber = Fiber(component)
            ..context = childContext // Propagate context
            ..parent = wipFiber
            ..effectTag = EffectTag.placement;
        }

        if (oldFiber != null) {
          oldFiber.effectTag = EffectTag.deletion;
          wipFiber.deletions ??= [];
          wipFiber.deletions!.add(oldFiber);
        }
      }

      // Advance old fiber chain
      if (oldFiber != null) {
        oldFiber = oldFiber.sibling;
      }

      // Link structure
      if (index == 0) {
        wipFiber.child = newFiber;
      } else if (component != null) {
        prevSibling?.sibling = newFiber;
      }

      prevSibling = newFiber;
      index++;
    }
  }

  /// Notifies all consumers subscribed to the [oldProviderFiber] that the context value changed.
  /// This marks the subscribers as dirty to trigger a re-render.
  void _notifyContextSubscribers(Fiber oldProviderFiber) {
    final subscribers = _dependencies[oldProviderFiber];
    if (subscribers != null) {
      // Iterate over a copy to avoid modification issues if any
      for (final subscriber in List.of(subscribers)) {
        _markDirty(subscriber);
      }
    }
  }

  /// Marks the given [fiber] as dirty (needing an update) and propagates the
  /// [hasChildWork] flag up the ancestor tree until the root or an already marked parent.
  void _markDirty(Fiber fiber) {
    fiber.forceUpdate = true;
    Fiber? parent = fiber.parent;
    while (parent != null && !parent.hasChildWork) {
      parent.hasChildWork = true;
      parent = parent.parent;
    }
  }

  /// Clones the child fibers of [currentChild] and attaches them to [parent].
  /// Used during partial bailout to create a new tree path for traversal.
  void _cloneChildFibers(
      Fiber parent, Fiber? currentChild, FiberContext childContext) {
    if (currentChild == null) return;

    Fiber? prevNewFiber;
    Fiber? oldFiber = currentChild;

    while (oldFiber != null) {
      final newFiber = Fiber(oldFiber.component);
      newFiber.effectTag = EffectTag.update; // Ensure effects run if needed
      newFiber.context = childContext; // Propagate context
      newFiber.alternate = oldFiber;
      newFiber.parent = parent;

      // Copy Flags
      newFiber.forceUpdate = oldFiber.forceUpdate;
      newFiber.hasChildWork = oldFiber.hasChildWork;

      // Copy Hooks (Shallow copy of the Map)
      newFiber.hooks = Map<Object, HookState>.of(oldFiber.hooks);
      newFiber.hookIndex = oldFiber.hookIndex;

      // Move Dependencies
      // The new fiber takes over the role of consumer from the old fiber.
      final providers = _precedents[oldFiber];
      if (providers != null) {
        for (final provider in providers) {
          _addDependency(newFiber, provider);
        }
        // We can effectively clear the old fiber's dependencies since it's being replaced/cloned
        _clearDependencies(oldFiber);
      }

      if (prevNewFiber != null) {
        prevNewFiber.sibling = newFiber;
      } else {
        parent.child = newFiber;
      }

      prevNewFiber = newFiber;
      oldFiber = oldFiber.sibling;
    }
  }

  /// Commits the work-in-progress tree to the current root.
  /// This applies all side effects (DOM updates in a real DOM, effects here).
  void _commitRoot() {
    if (_wipRoot == null) return;

    _commitWork(_wipRoot!);
    _currentRoot = _wipRoot;
    _wipRoot = null;
  }

  /// Recursively commits effects for the given [fiber] and its descendants.
  /// Handles placements, updates, and deletions.
  void _commitWork(Fiber fiber) {
    // 1. Commit deletions found in this fiber
    // These are children that were removed.
    if (fiber.deletions != null) {
      for (final deletion in fiber.deletions!) {
        _commitDeletion(deletion);
      }
    }

    // 2. Handle the effect on this fiber
    if (fiber.effectTag == EffectTag.placement) {
      // For a new component, we just run its effects (if any).
      // e.g. useEffect(() { print('mounted'); }, [])
      _runEffects(fiber);
    } else if (fiber.effectTag == EffectTag.update) {
      // For an update, we might need to run cleanup for previous effects
      // and then run new effects.
      // e.g. useEffect(() { print('updated'); }, [count])
      _runCleanup(fiber); // Cleanup old effects from the previous render
      _runEffects(fiber); // Run new effects
    }

    // 3. Recurse on children
    if (fiber.child != null) {
      _commitWork(fiber.child!);
    }
    if (fiber.sibling != null) {
      _commitWork(fiber.sibling!);
    }
  }

  /// Recursively commits deletions for the given [fiber] and its descendants.
  /// Ensures that cleanup effects are run for unmounted components.
  void _commitDeletion(Fiber fiber) {
    if (fiber.effectTag == EffectTag.deletion) {
      // Unmounting: Run cleanup functions for all effects on this fiber.
      // e.g. return () => print('unmounted'); inside useEffect
      _runCleanup(fiber);

      // Cleanup dependency tracking
      _clearDependencies(fiber);
    }

    // Recurse to cleanup children. Even though we don't have DOM nodes to remove,
    // we MUST traverse down to trigger unmount/cleanup hooks for the entire subtree.
    if (fiber.child != null) {
      _commitDeletion(fiber.child!);
    }
  }

  /// Runs the pending effects for the given [fiber].
  /// Stores the cleanup function returned by the effect.
  void _runEffects(Fiber fiber) {
    for (final hook in fiber.hooks.values) {
      if (hook.hasPendingEffect) {
        // 1. Run the effect
        final cleanup = hook.pendingEffect?.call();

        // 2. Store the cleanup function for the next cycle
        hook.cleanup = cleanup;

        // 3. Reset the flag
        hook.hasPendingEffect = false;
        hook.pendingEffect = null;
      }
    }
  }

  /// Runs the cleanup functions for the effects on the given [fiber].
  /// This is called before re-running effects or when unmounting.
  void _runCleanup(Fiber fiber) {
    // Iterate over all hooks for this fiber
    for (final hook in fiber.hooks.values) {
      // We only care about hooks that have effect logic

      final isUnmounting = fiber.effectTag == EffectTag.deletion;
      final willReRun = hook.hasPendingEffect;

      // If we are unmounting, OR if the effect is about to re-run,
      // we must clean up the previous run.
      if (isUnmounting || willReRun) {
        final cleanup = hook.cleanup;
        if (cleanup != null) {
          cleanup();
          // Clear the stored cleanup since it has been run
          hook.cleanup = null;
        }
      }
    }
  }

  /// Retrieves or creates the work-in-progress hook for the currently rendering fiber.
  /// Handles hook reuse during updates and creation during initial render.
  /// If [id] is provided, the hook is identified by that object and positional
  /// indexing is skipped.
  HookState _getWorkInProgressHook({Object? id}) {
    final fiber = _currentlyRenderingFiber!;

    // Identity logic: Use explicit ID if provided, otherwise fallback to positional index.
    final Object identity = id ?? fiber.hookIndex++;

    // Collision Check
    if (fiber.claimedHooks.contains(identity)) {
      throw StateError(
          'Hook identity collision: $identity. Ensure IDs are unique and do not conflict with positional indices.');
    }

    // Check if we have an existing hook from the previous render (alternate)
    // AND that we are updating the same component type.
    final bool isSameType =
        fiber.alternate?.component.runtimeType == fiber.component.runtimeType;

    if (isSameType &&
        fiber.alternate != null &&
        fiber.alternate!.hooks.containsKey(identity)) {
      // Reuse the hook object itself to maintain identity for stable setters
      final oldHook = fiber.alternate!.hooks[identity]!;

      // Update the fiber reference to the CURRENT fiber (Work In Progress).
      oldHook.fiber = fiber;

      fiber.hooks[identity] = oldHook;
      fiber.claimedHooks.add(identity);
      return oldHook;
    } else {
      // This is a new hook
      final newHook = HookState();
      newHook.fiber = fiber;
      fiber.hooks[identity] = newHook;
      fiber.claimedHooks.add(identity);
      return newHook;
    }
  }

  /// Runs cleanup for any hooks that were present in the previous render (alternate)
  /// but were not called (claimed) in the current render pass.
  void _cleanupUnclaimedHooks(Fiber fiber) {
    final alternate = fiber.alternate;
    if (alternate == null) return;

    for (final entry in alternate.hooks.entries) {
      final index = entry.key;
      final hook = entry.value;

      if (!fiber.claimedHooks.contains(index)) {
        // This hook was skipped this time. Run its cleanup.
        final cleanup = hook.cleanup;
        if (cleanup != null) {
          cleanup();
          // Clear state
          hook.cleanup = null;
        }
        hook.memoizedState = null;
        hook.hasPendingEffect = false;
        hook.pendingEffect = null;
      }
    }
  }

  (T, void Function(T)) useState<T>(T initialState, {Object? id}) {
    final hook = _getWorkInProgressHook(id: id);

    if (hook.memoizedState == const Object()) {
      hook.memoizedState = initialState;
    }

    T currentState = hook.memoizedState as T;

    // Capture the current reconciler instance to ensure updates happen on the correct tree.
    final reconciler = this;

    void setState(T newState) {
      if (newState == currentState) return; // Optimization

      // Basic state update: set value and re-render root
      hook.memoizedState = newState;

      // OPTIMIZATION: Mark this fiber as dirty
      if (hook.fiber != null) {
        reconciler._markDirty(hook.fiber!);
      }

      if (reconciler._currentRoot != null) {
        reconciler.reconcile(reconciler._currentRoot!.component);
      }
    }

    return (currentState, setState);
  }

  void useEffect(EffectCallback effect,
      {List<Object?>? dependencies, Object? id}) {
    final hook = _getWorkInProgressHook(id: id);

    bool hasChanged = true;

    if (hook.dependencies != null && dependencies != null) {
      hasChanged = !_areDependenciesEqual(hook.dependencies!, dependencies);
    }

    if (hasChanged) {
      hook.hasPendingEffect = true;
      hook.pendingEffect = effect;
    }

    hook.dependencies = dependencies;
  }

  T useContext<T>(Context<T> context, {Object? id}) {
    // Note: We access the hook even for context to allow for keyed identity/stability tracking
    // although the value lookup is O(1) from the fiber context.
    _getWorkInProgressHook(id: id);

    final fiber = _currentlyRenderingFiber;
    if (fiber == null) {
      throw StateError('useContext must be called during the render phase.');
    }

    // 1. O(1) Lookup
    // We try to find the value in the fiber's context map.
    // If not found, we use the default value from the Context object.
    final dynamic value = fiber.context.values[context] ?? context.defaultValue;

    // 2. Dependency Tracking
    // We need to subscribe to the provider that provided this value.
    final Fiber? providerFiber = fiber.context.roots[context];

    if (providerFiber != null) {
      _addDependency(fiber, providerFiber);
    }

    return value as T;
  }

  Ref<T> useRef<T>(T initialValue, {Object? id}) {
    final hook = _getWorkInProgressHook(id: id);
    if (hook.memoizedState == const Object()) {
      hook.memoizedState = Ref(initialValue);
    }
    return hook.memoizedState as Ref<T>;
  }

  T useResource<T>(T Function(void Function(void Function()) onDispose) create,
      List<Object?> keys,
      {Object? id}) {
    final hook = _getWorkInProgressHook(id: id);

    bool hasChanged = true;
    if (hook.dependencies != null) {
      hasChanged = !_areDependenciesEqual(hook.dependencies!, keys);
    }

    if (hasChanged) {
      // 1. Cleanup previous resource if it existed
      if (hook.cleanup != null) {
        if (hook.cleanup is Function) {
          hook.cleanup!();
        }
        hook.cleanup = null;
      }

      // 2. Create new resource
      void registerCleanup(void Function() cleanupFn) {
        hook.cleanup = cleanupFn;
      }

      final resource = create(registerCleanup);
      hook.memoizedState = resource;
      hook.dependencies = keys;
    }

    return hook.memoizedState as T;
  }

  /// Compares dependency lists for equality to determine if an effect should re-run.
  /// Returns true if all dependencies match; otherwise false.
  bool _areDependenciesEqual(List<Object?> oldDeps, List<Object?> newDeps) {
    if (oldDeps.length != newDeps.length) return false;
    for (int i = 0; i < oldDeps.length; i++) {
      if (oldDeps[i] != newDeps[i]) return false;
    }
    return true;
  }

  /// Helper to determine the context for a fiber's children.
  ///
  /// If [fiber] is a [ContextProvider], it returns a new context with the provided value.
  /// Otherwise, it returns [fiber.context] (inherited from parent).
  FiberContext _resolveContext(Fiber fiber) {
    if (fiber.component is ContextProvider) {
      final provider = fiber.component as ContextProvider;
      return fiber.context.fork(
        provider.context,
        provider.value,
        fiber,
      );
    }
    return fiber.context;
  }

  /// Registers a dependency: [consumer] depends on [provider].
  void _addDependency(Fiber consumer, Fiber provider) {
    _dependencies.putIfAbsent(provider, () => {}).add(consumer);
    _precedents.putIfAbsent(consumer, () => {}).add(provider);
  }

  /// Clears all dependencies for [consumer].
  /// This removes [consumer] from all providers it was subscribed to.
  void _clearDependencies(Fiber consumer) {
    final providers = _precedents[consumer];
    if (providers != null) {
      for (final provider in providers) {
        _dependencies[provider]?.remove(consumer);
      }
      _precedents.remove(consumer);
    }
  }
}

/// A persistent (copy-on-write) structure holding context values.
class FiberContext {
  final Map<Context, dynamic> values;
  final Map<Context, Fiber> roots;

  const FiberContext._(this.values, this.roots);

  /// Creates an empty context (root context).
  factory FiberContext.empty() {
    return const FiberContext._({}, {});
  }

  /// Creates a new context with [value] for [key], shadowing any previous value.
  /// [providerFiber] is the fiber producing this value (for dependency tracking).
  FiberContext fork(Context key, dynamic value, Fiber providerFiber) {
    // Shallow copy maps
    final newValues = Map<Context, dynamic>.of(values);
    final newRoots = Map<Context, Fiber>.of(roots);

    // Update
    newValues[key] = value;
    newRoots[key] = providerFiber;

    return FiberContext._(newValues, newRoots);
  }
}

enum EffectTag {
  placement,
  update,
  deletion,
}

/// A generic class to hold state for any hook (useState, useEffect, etc.)
class HookState {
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

  /// The fiber that owns this hook.
  Fiber? fiber;
}
