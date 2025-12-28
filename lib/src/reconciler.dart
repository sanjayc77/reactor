import 'component.dart';
import 'context.dart';
import 'hooks.dart';

/// Renders a [Component] tree to the host environment.
///
/// This is the entry point for mounting a DartReact application.
/// It creates the root Fiber and initiates the reconciliation loop.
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
  Reconciler.render(rootComponent);
}

class Reconciler {
  Fiber? _wipRoot;
  Fiber? _currentRoot;
  Fiber? _nextUnitOfWork;

  Fiber? _currentlyRenderingFiber;

  Reconciler._();

  static final Reconciler instance = Reconciler._();

  static void render(Component rootComponent) {
    instance.reconcile(rootComponent);
  }

  void reconcile(Component? rootComponent) {
    if (rootComponent == null) {
      return;
    }

    _wipRoot = Fiber(rootComponent)..alternate = _currentRoot;

    if (_currentRoot != null) {
      _wipRoot!.effectTag = EffectTag.update;
    } else {
      _wipRoot!.effectTag = EffectTag.placement;
    }

    _nextUnitOfWork = _wipRoot;

    _workLoop();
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
    bool isBailout = false;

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
        isBailout = true;
      } else {
        // Partial Bailout: This component's configuration is stable (props matched),
        // so we skip invoking `render()`. However, a descendant has scheduled an update
        // (marked via hasChildWork). We must traverse down to find and update that descendant.
        //
        // We clone the existing child fibers to create a new tree path consistent with the
        // work-in-progress tree, allowing us to continue traversal.
        _cloneChildFibers(fiber, fiber.alternate!.child);

        isBailout = true;
      }
    }

    // Return Early for Partial Bailout:
    // If we performed a partial bailout, we have already prepared the child tree (via cloning).
    // We return the first child to continue traversing down towards the dirty node.
    if (isBailout && fiber.child != null && fiber.alternate!.hasChildWork) {
      return fiber.child;
    }

    if (isBailout) {
      // Logic Flow:
      // If we reached here with isBailout=true, it means either:
      // 1. Full Bailout occurred (reused child, traversal stops).
      // 2. Partial Bailout occurred but there were no children (rare/impossible if hasChildWork is true).
      // In either case, we do not descend further. The `_workLoop` will proceed to the sibling or parent.
    } else {
      // STANDARD RENDER FLOW

      // Context Provider Update Check:
      // If this component is a ContextProvider and its value has changed,
      // we must propagate the update to all subscribed consumers.
      if (fiber.component is ContextProvider) {
        final newProvider = fiber.component as ContextProvider;
        final oldProvider = fiber.alternate?.component as ContextProvider?;

        if (oldProvider != null && newProvider.value != oldProvider.value) {
          _notifyContextSubscribers(fiber.alternate!);
        }
      }

      // 1. Render: Execute the component's render method to obtain the new child configuration.
      _currentlyRenderingFiber = fiber;
      fiber.hookIndex = 0;
      Iterable<Component>? children = fiber.component.render();
      _currentlyRenderingFiber = null;

      // 2. Reconcile: Compare new children with old fibers to update the tree.
      if (children != null) {
        _reconcileChildren(fiber, children);
      }
    }

    // 3. Continue Traversal
    // If we did strictly standard rendering (not bailout), we descend to child.
    if (!isBailout && fiber.child != null) {
      return fiber.child;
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

  /// Notifies all consumers subscribed to the [oldProviderFiber] that the context value changed.
  /// This marks the subscribers as dirty to trigger a re-render.
  void _notifyContextSubscribers(Fiber oldProviderFiber) {
    for (final subscriber in oldProviderFiber.contextSubscribers) {
      _markDirty(subscriber);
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
  void _cloneChildFibers(Fiber parent, Fiber? currentChild) {
    if (currentChild == null) return;

    Fiber? prevNewFiber;
    Fiber? oldFiber = currentChild;

    while (oldFiber != null) {
      final newFiber = Fiber(oldFiber.component);
      newFiber.alternate = oldFiber;
      newFiber.parent = parent;

      // Copy Flags
      newFiber.forceUpdate = oldFiber.forceUpdate;
      newFiber.hasChildWork = oldFiber.hasChildWork;

      // Copy Hooks (Shallow copy)
      newFiber.hooks = List.of(oldFiber.hooks);
      newFiber.hookIndex = oldFiber.hookIndex;

      // Copy Context Subscription info
      // We must preserve these so future updates to the provider can find these fibers (via alternate)
      // or if this fiber IS a provider, it keeps its subscribers.
      newFiber.contextSubscribers = Set.of(oldFiber.contextSubscribers);

      if (prevNewFiber != null) {
        prevNewFiber.sibling = newFiber;
      } else {
        parent.child = newFiber;
      }

      prevNewFiber = newFiber;
      oldFiber = oldFiber.sibling;
    }
  }

  /// Reconciles the children of [wipFiber] with the [newComponents].
  /// This process assumes a list reconciliation strategy.
  void _reconcileChildren(Fiber wipFiber, Iterable<Component> newComponents) {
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
          ..parent = wipFiber
          ..alternate = oldFiber
          ..effectTag = EffectTag.update;
      } else {
        if (component != null) {
          // Create new fiber
          newFiber = Fiber(component)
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
    for (final hook in fiber.hooks) {
      if (hook.hasPendingEffect) {
        // 1. Run the effect
        final cleanup = hook.pendingEffect?.call();

        // 2. Store the cleanup function for the next cycle
        // (This replaces whatever was there, but _runCleanup already cleared it)
        hook.memoizedState = cleanup;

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
    for (final hook in fiber.hooks) {
      // We only care about hooks that have effect logic

      final isUnmounting = fiber.effectTag == EffectTag.deletion;
      final willReRun = hook.hasPendingEffect;

      // If we are unmounting, OR if the effect is about to re-run,
      // we must clean up the previous run.
      if (isUnmounting || willReRun) {
        final cleanup = hook.memoizedState;
        if (cleanup is Function) {
          cleanup();
        }
        // Clear the stored cleanup since it has been run
        hook.memoizedState = null;
      }
    }
  }

  /// Retrieves or creates the work-in-progress hook for the currently rendering fiber.
  /// Handles hook reuse during updates and creation during initial render.
  HookState _getWorkInProgressHook() {
    final fiber = _currentlyRenderingFiber!;
    final index = fiber.hookIndex;

    // Check if we have an existing hook from the previous render (alternate)
    // AND that we are updating the same component type.
    final bool isSameType =
        fiber.alternate?.component.runtimeType == fiber.component.runtimeType;

    if (isSameType &&
        fiber.alternate != null &&
        fiber.alternate!.hooks.length > index) {
      // Reuse the hook object itself to maintain identity for stable setters
      final oldHook = fiber.alternate!.hooks[index];

      // Update the fiber reference to the CURRENT fiber (Work In Progress).
      // This ensures that when this hook triggers an update (e.g. setState),
      // it marks the currently active fiber tree as dirty.
      //
      // Note: React typically tracks the fiber that *created* the hook.
      // Here we simply update the reference to point to the WIP fiber, which will
      // become the current fiber after commit.
      oldHook.fiber = fiber;

      // In a more complex implementation we might copy and move pointers,
      // but sharing the instance works for our mutable state approach.
      fiber.hooks.add(oldHook);
      fiber.hookIndex++;
      return oldHook;
    } else {
      // This is a new hook
      final newHook = HookState();
      newHook.fiber = fiber;
      fiber.hooks.add(newHook);
      fiber.hookIndex++;
      return newHook;
    }
  }

  (T, void Function(T)) useState<T>(T initialState) {
    final hook = _getWorkInProgressHook();

    if (hook.memoizedState == const Object()) {
      hook.memoizedState = initialState;
    }

    T currentState = hook.memoizedState as T;

    void setState(T newState) {
      if (newState == currentState) return; // Optimization

      // Basic state update: set value and re-render root
      hook.memoizedState = newState;

      // OPTIMIZATION: Mark this fiber as dirty
      if (hook.fiber != null) {
        _markDirty(hook.fiber!);
      }

      if (_currentRoot != null) {
        reconcile(_currentRoot!.component);
      }
    }

    return (currentState, setState);
  }

  void useEffect(EffectCallback effect, [List<Object?>? dependencies]) {
    final hook = _getWorkInProgressHook();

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

  /// Compares dependency lists for equality to determine if an effect should re-run.
  /// Returns true if all dependencies match; otherwise false.
  bool _areDependenciesEqual(List<Object?> oldDeps, List<Object?> newDeps) {
    if (oldDeps.length != newDeps.length) return false;
    for (int i = 0; i < oldDeps.length; i++) {
      if (oldDeps[i] != newDeps[i]) return false;
    }
    return true;
  }

  T useContext<T>() {
    // 1. Start from the parent of the currently rendering fiber
    Fiber? fiber = _currentlyRenderingFiber?.parent;

    // 2. Traverse up the tree
    while (fiber != null) {
      if (fiber.component is ContextProvider<T>) {
        final provider = fiber.component as ContextProvider<T>;

        // OPTIMIZATION: Subscribe to the provider
        // We add the *currently rendering fiber* (the consumer) to the provider's subscribers list.
        // We are adding to the WIP provider fiber.
        if (_currentlyRenderingFiber != null) {
          fiber.contextSubscribers.add(_currentlyRenderingFiber!);
        }

        return provider.value;
      }
      fiber = fiber.parent;
    }

    // 3. If not found, throw error (or return null if we change design)
    throw StateError(
        'useContext<$T>(): No ContextProvider<$T> found in the ancestor tree.');
  }
}

/// Represents a unit of work in the fiber tree.
class Fiber {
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

  Fiber(this.component);

  /// The effect to be applied to the fiber during commit.
  EffectTag? effectTag;

  /// List of effects (deletions) to process for children.
  List<Fiber>? deletions;

  /// List of hooks for this component.
  List<HookState> hooks = [];

  /// Index to track which hook we are processing during render.
  int hookIndex = 0;

  /// OPTIMIZATION: Context Subscription

  /// If this fiber is a ContextProvider, this set tracks all fibers that subscribe to it.
  Set<Fiber> contextSubscribers = {};

  /// Optimization: If true, this fiber must render even if props match.
  bool forceUpdate = false;

  /// Optimization: If true, a descendant of this fiber requires an update.
  /// This is used to skip traversal of subtrees that don't need updates.
  bool hasChildWork = false;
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

  /// The dependencies array from the last render (specific to useEffect/useMemo)
  List<Object?>? dependencies;

  /// The new effect function waiting to run (specific to useEffect)
  Function? pendingEffect;

  /// Whether this hook needs to run its effect
  bool hasPendingEffect = false;

  /// The fiber that owns this hook.
  Fiber? fiber;
}
