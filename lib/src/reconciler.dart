import 'component.dart';
import 'context.dart';

/// A function that cleans up an effect.
typedef EffectCleanup = void Function();

/// A function that performs an effect and optionally returns a cleanup function.
typedef EffectCallback = EffectCleanup? Function();

/// Public hook: useState
///
/// Returns a stateful value, and a function to update it.
///
/// Example:
/// ```dart
/// final (count, setCount) = useState(0);
/// ```
(T, void Function(T)) useState<T>(T initialState) {
  return _Reconciler.instance.useState<T>(initialState);
}

/// Public hook: useEffect
///
/// Accepts a function that contains imperative, possibly effectful code.
///
/// Example:
/// ```dart
/// useEffect(() {
///   print('Mounted');
///   return () => print('Unmounted');
/// }, []);
/// ```
void useEffect(EffectCallback effect, [List<Object?>? dependencies]) {
  _Reconciler.instance.useEffect(effect, dependencies);
}

/// Public hook: useContext
///
/// Accepts a context type and returns the current value for that context.
/// The current value is determined by the nearest [ContextProvider<T>] above the calling component in the tree.
///
/// Throws if no provider for the given type is found.
///
/// Example:
/// ```dart
/// final theme = useContext<Theme>();
/// ```
T useContext<T>() {
  return _Reconciler.instance.useContext<T>();
}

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
  _Reconciler.render(rootComponent);
}

class _Reconciler {
  _Fiber? _wipRoot;
  _Fiber? _currentRoot;
  _Fiber? _nextUnitOfWork;

  _Fiber? _currentlyRenderingFiber;

  _Reconciler._();

  static final _Reconciler instance = _Reconciler._();

  static void render(Component rootComponent) {
    instance.reconcile(rootComponent);
  }

  void reconcile(Component? rootComponent) {
    if (rootComponent == null) {
      return;
    }

    _wipRoot = _Fiber(rootComponent)..alternate = _currentRoot;

    if (_currentRoot != null) {
      _wipRoot!.effectTag = _EffectTag.update;
    } else {
      _wipRoot!.effectTag = _EffectTag.placement;
    }

    _nextUnitOfWork = _wipRoot;

    _workLoop();
  }

  void _workLoop() {
    while (_nextUnitOfWork != null) {
      _nextUnitOfWork = _performUnitOfWork(_nextUnitOfWork!);
    }

    if (_wipRoot != null) {
      _commitRoot();
    }
  }

  _Fiber? _performUnitOfWork(_Fiber fiber) {
    // 1. Render the component to get children
    // In Reactor, the component instance itself IS the configuration.
    // We simply call render() on it.
    _currentlyRenderingFiber = fiber;
    fiber.hookIndex = 0;
    Iterable<Component>? children = fiber.component.render();
    _currentlyRenderingFiber = null;

    if (children == null) {
      return null;
    }

    // 2. Reconcile the children
    _reconcileChildren(fiber, children);

    // 3. Find the next unit of work
    if (fiber.child != null) {
      return fiber.child;
    }

    _Fiber? nextFiber = fiber;
    while (nextFiber != null) {
      if (nextFiber.sibling != null) {
        return nextFiber.sibling;
      }
      nextFiber = nextFiber.parent;
    }
    return null;
  }

  void _reconcileChildren(_Fiber wipFiber, Iterable<Component> newComponents) {
    _Fiber? oldFiber = wipFiber.alternate?.child;
    _Fiber? prevSibling;

    int index = 0;

    // Simple Loop for list reconciliation
    while (index < newComponents.length || oldFiber != null) {
      Component? component;
      if (index < newComponents.length) {
        component = newComponents.elementAt(index);
      }

      _Fiber? newFiber;

      final bool sameType = oldFiber != null &&
          component != null &&
          oldFiber.component.runtimeType == component.runtimeType;

      if (sameType) {
        // Update existing fiber
        // We reuse the fiber and just update the component (which holds the new props)
        newFiber = _Fiber(component)
          ..parent = wipFiber
          ..alternate = oldFiber
          ..effectTag = _EffectTag.update;
      } else {
        if (component != null) {
          // Create new fiber
          newFiber = _Fiber(component)
            ..parent = wipFiber
            ..effectTag = _EffectTag.placement;
        }

        if (oldFiber != null) {
          oldFiber.effectTag = _EffectTag.deletion;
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

  void _commitRoot() {
    if (_wipRoot == null) return;

    _commitWork(_wipRoot!);
    _currentRoot = _wipRoot;
    _wipRoot = null;
  }

  void _commitWork(_Fiber fiber) {
    // 1. Commit deletions found in this fiber
    // These are children that were removed.
    if (fiber.deletions != null) {
      for (final deletion in fiber.deletions!) {
        _commitDeletion(deletion);
      }
    }

    // 2. Handle the effect on this fiber
    if (fiber.effectTag == _EffectTag.placement) {
      // For a new component, we just run its effects (if any).
      // e.g. useEffect(() { print('mounted'); }, [])
      _runEffects(fiber);
    } else if (fiber.effectTag == _EffectTag.update) {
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

  void _commitDeletion(_Fiber fiber) {
    if (fiber.effectTag == _EffectTag.deletion) {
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

  void _runEffects(_Fiber fiber) {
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

  void _runCleanup(_Fiber fiber) {
    // Iterate over all hooks for this fiber
    for (final hook in fiber.hooks) {
      // We only care about hooks that have effect logic

      final isUnmounting = fiber.effectTag == _EffectTag.deletion;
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

  Hook _getWorkInProgressHook() {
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

      // In a more complex implementation we might copy and move pointers,
      // but sharing the instance works for our mutable state approach.
      fiber.hooks.add(oldHook);
      fiber.hookIndex++;
      return oldHook;
    } else {
      // This is a new hook
      final newHook = Hook();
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
      // Basic state update: set value and re-render root
      hook.memoizedState = newState;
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

  bool _areDependenciesEqual(List<Object?> oldDeps, List<Object?> newDeps) {
    if (oldDeps.length != newDeps.length) return false;
    for (int i = 0; i < oldDeps.length; i++) {
      if (oldDeps[i] != newDeps[i]) return false;
    }
    return true;
  }

  T useContext<T>() {
    // 1. Start from the parent of the currently rendering fiber
    _Fiber? fiber = _currentlyRenderingFiber?.parent;

    // 2. Traverse up the tree
    while (fiber != null) {
      if (fiber.component is ContextProvider<T>) {
        return (fiber.component as ContextProvider<T>).value;
      }
      fiber = fiber.parent;
    }

    // 3. If not found, throw error (or return null if we change design)
    throw StateError(
        'useContext<$T>(): No ContextProvider<$T> found in the ancestor tree.');
  }
}

/// Represents a unit of work in the fiber tree.
class _Fiber {
  /// The component instance associated with this fiber.
  Component component;

  /// The parent fiber in the fiber tree.
  _Fiber? parent;

  /// The child fiber in the fiber tree.
  _Fiber? child;

  /// The sibling fiber in the fiber tree.
  _Fiber? sibling;

  /// The alternate fiber in the fiber tree (used for reconciliation).
  _Fiber? alternate;

  _Fiber(this.component);

  /// The effect to be applied to the fiber during commit.
  _EffectTag? effectTag;

  /// List of effects (deletions) to process for children.
  List<_Fiber>? deletions;

  /// The list of hooks for this component.
  List<Hook> hooks = [];

  /// Index to track which hook we are processing during render.
  int hookIndex = 0;
}

enum _EffectTag {
  placement,
  update,
  deletion,
}

/// A generic class to hold state for any hook (useState, useEffect, etc.)
class Hook {
  /// The stored value (e.g., current count for useState, or cleanup fn for useEffect)
  dynamic memoizedState = const Object();

  /// The dependencies array from the last render (specific to useEffect/useMemo)
  List<Object?>? dependencies;

  /// The new effect function waiting to run (specific to useEffect)
  Function? pendingEffect;

  /// Whether this hook needs to run its effect
  bool hasPendingEffect = false;
}
