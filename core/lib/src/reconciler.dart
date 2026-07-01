import 'dart:developer' as developer;
import 'package:meta/meta.dart';
import 'component.dart';
import 'builtins.dart';
import 'fiber.dart';
import 'utils.dart';

/// Callback that tells the host to run reconcile once more.
typedef ReconcilerUpdateCallback = void Function(Reconciler);

/// Renders a [Component] tree to the host environment.
///
/// This is the entry point for mounting a Reactor application.
/// Each call to [reconcile] creates a new [Reconciler] instance, effectively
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
///   reconcile(const MyApp());
/// }
/// ```
Reconciler reconcile(
  Component rootComponent, [
  ReconcilerUpdateCallback? onNeedUpdate,
  bool debug = true,
  String? debugName,
]) {
  void defaultUpdateCallback(Reconciler reconciler) => reconciler.reconcile();
  return Reconciler(
    rootComponent,
    onNeedUpdate ?? defaultUpdateCallback,
    debug: debug,
    debugName: debugName,
  );
}

/// The core reconciler engine for Reactor, managing a component tree.
class Reconciler {
  /// The root fiber of the component tree.
  late final Fiber _rootFiber;

  /// Returns the root fiber of the component tree.
  Fiber get rootFiber => _rootFiber;

  /// Whether debugging features are active for this reconciler instance.
  final bool debug;

  /// A debug name to identify this reconciler (e.g. for multi-view setup).
  final String? debugName;

  /// The currently active reconciler (processing a component render).
  /// Hooks use this to find the correct instance.
  static Reconciler? current;

  final BucketQueue _dirtyQueue = BucketQueue();

  /// The currently executing fiber in this reconciler.
  Fiber? _currentFiber;

  /// Callback to notify the host environment that an update is needed.
  final void Function(Reconciler) onNeedUpdate;

  /// Hooks scheduled for execution.
  final List<HookState> _effectQueue = [];

  /// Creates a new [Reconciler] managing a component tree starting from
  /// [rootComponent].
  Reconciler(
    Component rootComponent,
    this.onNeedUpdate, {
    this.debug = true,
    this.debugName,
  }) {
    _rootFiber = Fiber(id: 0, component: rootComponent, reconciler: this);
    // Mark the root as dirty immediately so the first reconcile() mounts it.
    _rootFiber.markAsDirty(force: true);
  }

  /// Optional: Allow updating the root's props from the outside.
  void update(Component newComponent) {
    if (_rootFiber.component != newComponent) {
      _rootFiber.component = newComponent;
      _rootFiber.markAsDirty();
    }
  }

  /// Reassembles the entire component tree, forcing all fibers to re-render.
  ///
  /// This is typically called during a hot reload to ensure that new code
  /// in the render methods is executed.
  void reassemble() {
    walkFiber(_rootFiber, (fiber) {
      fiber.isDirty = true;
      // Clear spatial reduction cache to ensure Gather/Capture recompute
      // their results with the new state after hot reload.
      fiber.yeets?.reduced = null;
      return true;
    });
    _dirtyQueue.add(_rootFiber);
    onNeedUpdate(this);
  }

  /// Returns true if the reconciler needs to run again.
  bool get needsReconcile => _dirtyQueue.isNotEmpty;

  /// The main execution loop invoked by whatever external Host/Engine wraps this implementation.
  void reconcile() {
    // Is reconciling currently ?
    if (Reconciler.current != null) {
      return;
    }

    Reconciler.current = this;
    try {
      // Loop iteratively until both queues are fully drained.
      while (_dirtyQueue.isNotEmpty || _effectQueue.isNotEmpty) {
        // 1. Process all pending updates.
        while (_dirtyQueue.isNotEmpty) {
          final fiber = _dirtyQueue.removeFirst();
          _reconcileFiber(fiber);
        }

        // 2. Run effects post-reconciliation.
        if (_effectQueue.isNotEmpty) {
          final pendingEffects = List<HookState>.from(_effectQueue);
          _effectQueue.clear();

          for (var hook in pendingEffects) {
            // a) Swap: We must terminate the previous version of this
            // effect before starting the new one.
            hook.cleanup?.call();
            // b) Execute: Invoke the new effect logic.
            hook.cleanup = hook.pendingEffect?.call();
            // c) Reset: Mark this hook as clean.
            hook.hasPendingEffect = false;
            hook.pendingEffect = null;
          }
        }
      }
    } finally {
      Reconciler.current = null;
    }
  }

  /// Disposes of the reconciler and its entire fiber tree.
  void dispose() {
    _rootFiber.dispose();
    _dirtyQueue.clear();
    _effectQueue.clear();
  }

  void _reconcileFiber(Fiber fiber) {
    // 1. Clean Check (Fast path bailout)
    if (!fiber.isDirty) {
      return;
    }

    // 2. Execute Component Lifecycle
    final childComponents = _executeFiber(fiber);

    // 3. Diff and Align Topology
    _reconcileChildren(fiber, childComponents);

    // 4. Reconcile children recursively
    for (var childFiber in fiber.children) {
      _reconcileFiber(childFiber);
    }

    // 5. Reconcile continuations
    if (fiber.next != null) {
      _reconcileFiber(fiber.next!);
    }
  }

  Iterable<Component>? _executeFiber(Fiber fiber) {
    // Build fiber continuation if fiber's component is a Gather.
    if (fiber.component is Gather) {
      _buildContinuation(fiber);
    }

    _currentFiber = fiber;
    final childComponents = fiber.execute();
    _currentFiber = null;

    // After execution, if any hook has a pending effect,
    // add it to the reconciler's global effect queue.
    for (var hook in fiber.hooks) {
      if (hook.hasPendingEffect) _effectQueue.add(hook);
    }

    // Mark structurally clean post-execution.
    fiber.isDirty = false;
    return childComponents;
  }

  void _buildContinuation(Fiber fiber) {
    final gather = fiber.component as Gather;

    // 1. Initialize the Resume continuation if it doesn't exist
    fiber.next ??= Fiber(
      id: generateId(),
      component: const Resume(),
      reconciler: fiber.reconciler,
      parent: fiber,
      yeets: fiber.yeets, // Inherit outer scope
    );

    // 2. Polymorphic Strategy Selection
    if (gather is Capture) {
      // Strategy A: Registry-Based aggregation (Logical Routing)
      fiber.yeets = YeetState(
        id: fiber.id,
        root: fiber.next!,
        emit: YeetState.fromEmitter(defaultEmitter),
        gather: (f, self, scope) {
          // Look up the registry by the context key defined on the component.
          final ref = f.context.values[gather.context];
          if (ref == null) return []; // Fallback if no values captured yet

          final registry = ref.value as Map<Fiber, dynamic>;

          final sortedFibers = registry.keys.toList()
            ..removeWhere((k) => !self && k == f)
            ..sort();
          return sortedFibers.map((f) => registry[f]).toList();
        },
      );
    } else {
      // Strategy B: Tree-Walking aggregation (Topological Routing)
      fiber.yeets = YeetState(
        id: fiber.id,
        root: fiber.next!,
        emit: YeetState.fromEmitter(
          gather is MapReducer ? gather.mapper : defaultEmitter,
        ),
        gather: (f, self, scope) =>
            YeetState.fromReducer(f, self, scope, gather.reducer),
      );
    }
  }

  void _reconcileChildren(Fiber parent, Iterable<Component>? newComponents) {
    if (newComponents == null) {
      if (parent.children.isNotEmpty) {
        for (final child in parent.children) {
          child.dispose();
        }
        parent.children = const [];
      }
      return;
    }

    if (newComponents is Component) {
      final oldChildren = parent.children;
      Fiber? matchedFiber;

      // Match by key if present, otherwise match by index (first unkeyed child)
      if (newComponents.key != null) {
        for (final child in oldChildren) {
          if (child.component.key == newComponents.key) {
            matchedFiber = child;
            break;
          }
        }
      } else {
        for (final child in oldChildren) {
          if (child.component.key == null) {
            matchedFiber = child;
            break;
          }
        }
      }

      // Dispose all other old children
      for (final child in oldChildren) {
        if (child != matchedFiber) {
          child.dispose();
        }
      }

      final Fiber newChild;
      if (matchedFiber != null &&
          matchedFiber.component.runtimeType == newComponents.runtimeType) {
        newChild = matchedFiber;
        if (newChild.component != newComponents) {
          assert(() {
            if (newChild.component.runtimeType == newComponents.runtimeType &&
                !identical(newChild.component, newComponents) &&
                newComponents.props == null) {
              final name = newComponents.runtimeType.toString();
              final baseName = name.split('<').first;
              if (baseName != 'Gather' &&
                  baseName != 'Capture' &&
                  baseName != 'MapReducer' &&
                  baseName != 'Resume' &&
                  baseName != 'Yeet' &&
                  baseName != 'ContextProvider' &&
                  baseName != 'Render') {
                developer.log(
                  'Performance Warning: $name is not const and does not '
                  'override props. It will always re-render when its '
                  'parent changes.',
                  name: 'reactor.performance',
                );
              }
            }
            return true;
          }());
          newChild.component = newComponents;
          newChild.markAsDirty();
          newChild.next?.markAsDirty();
        } else {
          newChild.component = newComponents;
        }
        newChild.index = 0;
      } else {
        matchedFiber?.dispose();
        newChild = Fiber(
          id: generateId(),
          component: newComponents,
          reconciler: parent.reconciler,
          parent: parent,
        );
        newChild.index = 0;
      }
      parent.children = [newChild];
      return;
    }

    // 0. Remove all children if no new components are provided.
    if (newComponents.isEmpty) {
      if (parent.children.isNotEmpty) {
        for (final child in parent.children) {
          child.dispose();
        }
        parent.children = const [];
      }
      return;
    }

    final oldChildren = parent.children;
    final List<Fiber> newChildren = [];

    // 1. Pre-scan: Map all old children by their keys for O(1) lookup
    final Map<Object, Fiber> oldKeyMap = {};
    final List<Fiber> unkeyedOldChildren = [];

    for (final child in oldChildren) {
      if (child.component.key != null) {
        oldKeyMap[child.component.key!] = child;
      } else {
        unkeyedOldChildren.add(child);
      }
    }

    int unkeyedIndex = 0;

    // 2. Main Reconciliation Loop
    int i = 0;
    for (final newComponent in newComponents) {
      Fiber? matchedFiber;

      // A. Attempt to find a match by Key
      if (newComponent.key != null) {
        matchedFiber = oldKeyMap.remove(newComponent.key);
      }
      // B. Attempt to find a match by Index (for unkeyed components)
      else if (unkeyedIndex < unkeyedOldChildren.length) {
        matchedFiber = unkeyedOldChildren[unkeyedIndex++];
      }

      // 3. Process the Match
      if (matchedFiber != null &&
          matchedFiber.component.runtimeType == newComponent.runtimeType) {
        final fiber = matchedFiber;
        // Found a matching fiber! Update it.
        if (fiber.component != newComponent) {
          assert(() {
            if (fiber.component.runtimeType == newComponent.runtimeType &&
                !identical(fiber.component, newComponent) &&
                newComponent.props == null) {
              final name = newComponent.runtimeType.toString();
              final baseName = name.split('<').first;
              // Ignore internal framework primitives:
              // - Gather, Capture, MapReducer: Spatial reduction boundaries
              //   that wrap closures.
              // - Resume: Continuation placeholder component managed by
              //   the engine.
              // - Yeet: Spatial emission leaf node.
              // - ContextProvider: Framework provider which safely propagates
              //   context value changes.
              // - Render: Internal rendering/layout bridge widget that
              //   wraps the measure closure.
              if (baseName != 'Gather' &&
                  baseName != 'Capture' &&
                  baseName != 'MapReducer' &&
                  baseName != 'Resume' &&
                  baseName != 'Yeet' &&
                  baseName != 'ContextProvider' &&
                  baseName != 'Render') {
                developer.log(
                  'Performance Warning: $name is not const and does not '
                  'override props. It will always re-render when its '
                  'parent changes.',
                  name: 'reactor.performance',
                );
              }
            }
            return true;
          }());
          fiber.component = newComponent;
          fiber.markAsDirty();

          // Also schedule update for the continuation fiber. We do this so that
          // if the closure of the Gather changes, it gets updated.
          fiber.next?.markAsDirty();
        } else {
          // Stale closure prevention: Update the component reference on the
          // fiber during a bailout to ensure the latest closures are
          // accessible.
          fiber.component = newComponent;
        }

        fiber.index = i;
        newChildren.add(fiber);
      } else {
        // 4. No match found: Dispose old fiber and mount a new one.
        matchedFiber?.dispose();

        final newFiber = Fiber(
          id: generateId(),
          component: newComponent,
          reconciler: parent.reconciler,
          parent: parent,
        );
        newFiber.index = i;
        newChildren.add(newFiber);
      }
      i++;
    }

    // 5. Cleanup: Any fibers left in oldKeyMap or unkeyedOldChildren were
    // abandoned.
    for (var fiber in oldKeyMap.values) {
      fiber.dispose();
    }
    for (int i = unkeyedIndex; i < unkeyedOldChildren.length; i++) {
      unkeyedOldChildren[i].dispose();
    }

    parent.children = newChildren;
  }

  /// Schedules the given [fiber] for a reconciliation update.
  ///
  /// This is an internal framework method and should not be called directly.
  /// Use [Fiber.markAsDirty] instead.
  @internal
  void scheduleUpdate(Fiber fiber, {bool force = false}) {
    // If already scheduled, do nothing unless forced.
    if (fiber.isDirty && !force) return;

    final wasEmpty = _dirtyQueue.isEmpty;

    fiber.isDirty = true;
    _dirtyQueue.add(fiber);

    if (wasEmpty && Reconciler.current != this) {
      onNeedUpdate(this);
    }
  }

  int _nextId = 1;

  /// Generates a unique identifier for constructing new Fiber nodes.
  int generateId() => _nextId++;

  /// The current fiber executing.
  Fiber get currentFiber {
    return _currentFiber ??
        (throw Exception(
          'No current fiber. Hooks must be called inside a component '
          'render method.',
        ));
  }

  /// Internal hook implementation for [useState].
  (T, void Function(T)) useState<T>(T initialState, [String? debugLabel]) {
    final fiber = currentFiber;
    final hook = fiber.currentHook;
    hook.debugType = debugLabel ?? 'useState';

    if (hook.memoizedState == const Object()) {
      if (initialState is T Function()) {
        hook.memoizedState = initialState();
      } else {
        hook.memoizedState = initialState;
      }
    }

    T currentState = hook.memoizedState as T;

    void setState(T newState) {
      final latestState = hook.memoizedState as T;
      if (newState == latestState) {
        return;
      }

      // Basic state update: set value and re-render root
      hook.memoizedState = newState;

      // OPTIMIZATION: Mark this fiber as dirty
      fiber.markAsDirty();
    }

    return (currentState, setState);
  }

  /// Internal hook implementation for [useEffect].
  void useEffect(
    EffectCallback effect, {
    List<Object?>? dependencies,
    String? debugLabel,
  }) {
    final fiber = currentFiber;
    final hook = fiber.currentHook;
    hook.debugType = debugLabel ?? 'useEffect';

    bool hasChanged = true;

    if (hook.dependencies is List<Object?> && dependencies != null) {
      hasChanged = !_areDependenciesEqual(
        hook.dependencies as List<Object?>,
        dependencies,
      );
    }

    if (hasChanged) {
      hook.hasPendingEffect = true;
      hook.pendingEffect = effect;
    }

    hook.dependencies = dependencies;
  }

  /// Internal hook implementation for [useProvider].
  Fiber? useProvider<T>(Context<T> context) {
    final fiber = useFiber();
    return fiber.context.roots[context];
  }

  /// Internal hook implementation for [useContext].
  T useContext<T>(Context<T> context) {
    final fiber = useFiber();

    // 1. O(1) Lookup (Retrieval)
    final Ref? ref = fiber.context.values[context];
    final value = ref != null ? ref.value : context.defaultValue;
    if (value == null && null is! T) {
      throw Exception("No value found for context ${context.debugName}");
    }

    // 2. Dependency Tracking (Subscription)
    // We need to subscribe to the provider that provided this value.
    final providerFiber = useProvider(context);
    if (providerFiber != null) {
      useResource<void>(
        (dispose) {
          providerFiber.dependents.add(fiber);
          dispose(() {
            providerFiber.dependents.remove(fiber);
          });
        },
        [providerFiber],
        'useContext',
        context.debugName,
      );
    }

    return value;
  }

  /// Internal hook implementation for [useCapture].
  void useCapture<T>(Context context, T value) {
    final fiber = useFiber();
    // 1. Find the Registry provided by the Capture boundary
    final Map<Fiber, T> registry = useContext(context) as Map<Fiber, T>;
    final providerFiber = useProvider(context);

    // Register cleanup so that when the fiber is disposed, it is removed
    // from the registry
    useResource(
      (dispose) {
        dispose(() {
          registry.remove(fiber);
          providerFiber?.next?.markAsDirty();
        });
        return null;
      },
      [registry, providerFiber],
      'useCapture',
      context.debugName,
    );

    // 2. Push the value
    if (registry[fiber] != value) {
      registry[fiber] = value;

      // 3. Mark the boundary's continuation for re-render
      providerFiber?.next?.markAsDirty();
    }
  }

  /// Internal hook implementation for [useRef].
  Ref<T> useRef<T>(T initialValue, [String? debugLabel]) {
    final hook = currentFiber.currentHook;
    hook.debugType = debugLabel ?? 'useRef';
    if (hook.memoizedState == const Object()) {
      hook.memoizedState = Ref<T>(initialValue);
    }
    return hook.memoizedState as Ref<T>;
  }

  /// Internal hook implementation for [useResource].
  T useResource<T>(
    T Function(void Function(void Function()) onDispose) create,
    List<Object?> dependencies, [
    String? debugType,
    String? debugLabel,
  ]) {
    final hook = currentFiber.currentHook;
    hook.debugType = debugLabel ?? debugType ?? 'useResource';

    bool hasChanged = true;
    if (hook.dependencies is List<Object?>) {
      hasChanged = !_areDependenciesEqual(
        hook.dependencies as List<Object?>,
        dependencies,
      );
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
      hook.dependencies = dependencies;
    }

    final state = hook.memoizedState;
    if (state == const Object() ||
        (state != null &&
            state.runtimeType == Object &&
            (T == Null || T.toString() == 'void'))) {
      return null as T;
    }

    return state as T;
  }

  /// Internal hook implementation for [useFiber].
  Fiber useFiber() {
    return currentFiber;
  }

  /// Internal hook implementation for [useHook].
  HookState useHook([String? debugLabel]) {
    final hook = currentFiber.currentHook;
    hook.debugType = debugLabel ?? hook.debugType ?? 'useHook';
    return hook;
  }

  /// A sentinel object used to represent `null` hook dependencies or values in
  /// single-dependency hooks ([useOne], [useVersion]) to avoid ambiguous
  /// comparison with uninitialized hook states.
  static const Object _nullSentinel = Object();

  /// Internal hook implementation for [useOne].
  T useOne<T>(T Function() factory, Object? dependency, [String? debugLabel]) {
    final hook = currentFiber.currentHook;
    hook.debugType = debugLabel ?? 'useOne';
    final storedDep = dependency ?? _nullSentinel;
    bool hasChanged = true;
    if (hook.dependencies != null && hook.dependencies is! List) {
      final cachedDep = hook.dependencies;
      hasChanged = !identical(cachedDep, storedDep) && cachedDep != storedDep;
    }
    if (hasChanged) {
      hook.memoizedState = factory();
      hook.dependencies = storedDep;
    }
    return hook.memoizedState as T;
  }

  /// Internal hook implementation for [useVersion].
  int useVersion<T>(T value, [String? debugLabel]) {
    final hook = currentFiber.currentHook;
    hook.debugType = debugLabel ?? 'useVersion';
    final storedVal = value ?? _nullSentinel;
    if (hook.dependencies == null || hook.dependencies is List) {
      hook.memoizedState = 0;
      hook.dependencies = storedVal;
    } else {
      final cachedValue = hook.dependencies;
      if (!identical(cachedValue, storedVal) && cachedValue != storedVal) {
        hook.memoizedState = (hook.memoizedState as int) + 1;
        hook.dependencies = storedVal;
      }
    }
    return hook.memoizedState as int;
  }

  /// Compares dependency lists for equality to determine if an effect should
  /// re-run.
  /// Returns true if all dependencies match; otherwise false.
  bool _areDependenciesEqual(List<Object?> oldDeps, List<Object?> newDeps) {
    if (oldDeps.length != newDeps.length) return false;
    for (int i = 0; i < oldDeps.length; i++) {
      if (!identical(oldDeps[i], newDeps[i]) && oldDeps[i] != newDeps[i]) {
        return false;
      }
    }
    return true;
  }
}
