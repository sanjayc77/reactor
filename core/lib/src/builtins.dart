import 'package:reactor_core/src/fiber.dart';

import 'component.dart';
import 'hooks.dart';

/// Base class for components that provide a context value to their descendants.
abstract class Provider<T> extends Component {
  /// The [Context] instance associated with this provider.
  final Context<T> context;

  /// The child component structure.
  final Component? child;

  /// The value to provide to descendants subscribing to this context.
  final dynamic value;

  /// Creates a new [Provider] component.
  const Provider({
    super.key,
    required this.context,
    required this.child,
    required this.value,
  });

  @override
  get props => (context, child, value);

  @override
  Map<String, dynamic> toDebugJSON() => {
    ...super.toDebugJSON(),
    'context': context.debugName ?? context.runtimeType.toString(),
    'value': value.toString(),
  };

  @override
  Iterable<Component>? render() {
    final fiber = useFiber();
    fiber.provide(context, value);
    return child;
  }
}

/// A key for a context value.
///
/// Use [createContext] to create a new [Context] object.
class Context<T> {
  /// The fallback value returned when no matching [Provider] is found in the
  /// ancestry.
  final T? defaultValue;

  /// An optional debug name to identify this context.
  final String? debugName;

  /// Creates a new [Context] with an optional default value and debug name.
  const Context({this.defaultValue, this.debugName});
}

/// Creates a [Context] object with a default value.
///
/// The default value is returned by [useContext] when there is no matching
/// [ContextProvider] above the component in the tree.
Context<T> createContext<T>(T? defaultValue, [String? debugName]) {
  return Context<T>(defaultValue: defaultValue, debugName: debugName);
}

/// A component that provides a value for a specific [Context] to its
/// descendants.
final class ContextProvider<T> extends Provider<T> {
  /// Creates a new [ContextProvider] component.
  const ContextProvider({
    super.key,
    required super.context,
    required T super.value,
    required super.child,
  });
}

/// A pure function that combines a local value and its children's results.
///
/// [localValue] is the value yeeted by the current node (null if it's a
/// branch).
/// [childrenResults] is a list of results already reduced from the subtrees.
typedef SpatialReducer<T, R> =
    R Function(T? localValue, List<R> childrenResults);

/// A function that maps a yeeted value of type [T] before propagation.
typedef SpatialEmitter<T> = T Function(T value);

/// The default emitter that returns the yielded value unchanged.
T defaultEmitter<T>(T value) => value;

/// The default accumulator reducer that gathers all yielded values in a list.
R defaultAccumulater<T, R>(T? localValue, List<R> childrenResults) {
  return [
        ?localValue,
        ...childrenResults.expand((list) => list as Iterable),
      ].toList()
      as R;
}

/// The default reducer that selects the first non-null yielded value.
R defaultReducer<T, R>(T? localValue, List<R> childrenResults) {
  return (localValue ?? childrenResults.firstOrNull) as R;
}

/// A spatial boundary component that gathers values yielded by descendants.
final class Gather<T> extends Component {
  /// The children components to render inside this boundary.
  final Iterable<Component> children;

  /// A builder function that constructs the layout from the gathered values.
  final Iterable<Component>? Function(List<T> values) then;

  /// The spatial reducer to aggregate values.
  final SpatialReducer reducer;

  /// Creates a new [Gather] boundary.
  const Gather({
    super.key,
    required this.children,
    required this.then,
    this.reducer = defaultAccumulater,
  });

  @override
  get props => (children, then, reducer);

  @override
  Map<String, dynamic> toDebugJSON() => {
    ...super.toDebugJSON(),
    'childrenCount': children.length,
    'reducer': reducer.runtimeType.toString(),
  };

  @override
  Iterable<Component>? render() {
    return children;
  }

  /// Internal helper to invoke [then] with safely cast values.
  Iterable<Component>? executeThen(dynamic values) {
    return then((values as List).cast<T>().toList());
  }
}

/// A keyed spatial gather boundary that intercepts values yielded to a
/// specific [Context].
final class Capture<T> extends Gather<T> {
  /// The context associated with this capture boundary.
  final Context<T> context;

  /// Creates a new [Capture] boundary.
  const Capture({
    super.key,
    required this.context,
    required super.children,
    required super.then,
  });

  @override
  get props => (context, children, then, reducer);

  @override
  Iterable<Component>? render() {
    final fiber = useFiber();

    // 1. Create a Registry (Stable across renders via useResource)
    final registry = useResource(
      (dispose) => <Fiber, T>{},
      [],
      context.debugName ?? 'Capture',
    );

    // 2. Provide the Registry down the tree
    fiber.provide(context, registry);

    // 3. Render children
    return children;
  }
}

/// A gather boundary that maps each yielded value before executing a reducer.
final class MapReducer<T, R> extends Gather<T> {
  /// The function to map yielded values.
  final SpatialEmitter mapper;

  /// Creates a new [MapReducer] boundary.
  const MapReducer({
    super.key,
    required super.children,
    required super.then,
    this.mapper = defaultEmitter,
    super.reducer = defaultReducer,
  });

  @override
  get props => (mapper, children, then, reducer);
}

/// A leaf component that yields a value upwards to the nearest [Gather]
/// boundary.
final class Yeet<T> extends Component {
  /// The value to yield upwards.
  final T value;

  /// Creates a new [Yeet] component.
  const Yeet({super.key, required this.value});

  @override
  get props => (value,);

  @override
  Map<String, dynamic> toDebugJSON() => {
    ...super.toDebugJSON(),
    'value': value.toString(),
  };

  @override
  Iterable<Component>? render() {
    final fiber = useFiber();
    fiber.yeet(value);

    // Yeet is a leaf node, that does not render any children.
    return null;
  }
}

/// A placeholder component that signals the end of a capture boundary.
///
/// This component is used in combination with the [Gather] component to
/// establish a boundary that intercepts values yielded by [Yeet] in descendant
/// components.
final class Resume extends Component {
  /// Creates a new [Resume] placeholder.
  const Resume({super.key});

  @override
  Iterable<Component>? render() {
    final fiber = useFiber() as Fiber;
    final parent = fiber.parent!;

    // The parent should always be a Gather component with yeets.
    final yeets = parent.yeets!;
    final gather = parent.component as Gather;

    // Run the gather, passing the parent as the starting point.
    final results = yeets.gather(parent, false, yeets);

    // Return the results of the gather as the children of the Resume component.
    return gather.executeThen(results);
  }
}

/// A function that cleans up an effect.
typedef EffectCleanup = void Function();

/// A function that performs an effect and optionally returns a cleanup
/// function.
typedef EffectCallback = EffectCleanup? Function();

/// A stable, mutable reference to a context value.
/// Shared across a subtree to enable instant propagation.
class Ref<T> {
  /// The current mutable value referenced by this object.
  T value;

  /// Creates a new stable [Ref] with an initial value.
  Ref(T initialValue) : value = initialValue;
}
