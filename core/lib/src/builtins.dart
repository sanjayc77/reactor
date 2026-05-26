import 'package:reactor_core/src/fiber.dart';

import 'component.dart';
import 'hooks.dart';

abstract class Provider<T> extends Component {
  final Context<T> context;
  final Component? child;
  final dynamic value;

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
  final T? defaultValue;
  final String? debugName;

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
typedef SpatialReducer<T, R> = R Function(
    T? localValue, List<R> childrenResults);

typedef SpatialEmitter<T> = T Function(T value);

T defaultEmitter<T>(T value) => value;

R defaultAccumulater<T, R>(T? localValue, List<R> childrenResults) {
  return [
    if (localValue != null) localValue,
    ...childrenResults.expand((list) => list as Iterable),
  ].toList() as R;
}

R defaultReducer<T, R>(T? localValue, List<R> childrenResults) {
  return (localValue ?? childrenResults.firstOrNull) as R;
}

final class Gather<T> extends Component {
  final Iterable<Component> children;
  final Iterable<Component>? Function(List<T> values) then;
  final SpatialReducer reducer;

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

  /// Internal helper to allow the Reconciler to cast dynamic lists.
  Iterable<Component>? executeThen(dynamic values) {
    return then((values as List).cast<T>().toList());
  }
}

final class Capture<T> extends Gather<T> {
  final Context<T> context;

  const Capture({
    super.key,
    required this.context,
    required super.children,
    required super.then,
  });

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

final class MapReducer<T, R> extends Gather<T> {
  final SpatialEmitter mapper;

  const MapReducer({
    super.key,
    required super.children,
    required super.then,
    this.mapper = defaultEmitter,
    super.reducer = defaultReducer,
  });
}

final class Yeet<T> extends Component {
  final T value;

  const Yeet({super.key, required this.value});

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
  T value;

  Ref(T initialValue) : value = initialValue;
}
