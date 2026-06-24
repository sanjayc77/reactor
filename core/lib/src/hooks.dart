import 'package:reactor_core/src/fiber.dart';

import 'builtins.dart';
import 'reconciler.dart';

/// Helper to get the current reconciler or throw.
Reconciler get currentReconciler {
  final reconciler = Reconciler.current;
  if (reconciler == null) {
    throw StateError(
      'Hooks can only be called while a component is rendering.',
    );
  }
  return reconciler;
}

/// Public hook: useState
///
/// Returns a stateful value, and a function to update it.
///
/// Example:
/// ```dart
/// final (count, setCount) = useState(0);
/// ```
(T, void Function(T)) useState<T>(T initialState, [String? debugLabel]) {
  return currentReconciler.useState<T>(initialState, debugLabel);
}

/// Public hook: useReducer
///
/// An alternative to [useState] that accepts a reducer function
/// of type `(state, action) => newState`,
/// and returns the current state paired with a stable `dispatch` function.
///
/// Example:
/// ```dart
/// final (state, dispatch) = useReducer((state, action) {
///   return switch (action) {
///     'increment' => state + 1,
///     'decrement' => state - 1,
///     _ => state,
///   };
/// }, 0);
/// ```
(State, void Function(Action)) useReducer<State, Action>(
  State Function(State, Action) reducer,
  State initialState, [
  String? debugLabel,
]) {
  final (state, setState) = useState<State>(
    initialState,
    debugLabel ?? 'useReducer',
  );

  final latestReducer = useLatestRef(reducer);
  final latestState = useLatestRef(state);

  final dispatch = useCallback((Action action) {
    final nextState = latestReducer.value(latestState.value, action);
    setState(nextState);
  }, const []);

  return (state, dispatch);
}

/// Public hook: useMemo
///
/// Returns a memoized value.
///
/// Example:
/// ```dart
/// final value = useMemo(() => computeExpensiveValue(a, b), [a, b]);
/// ```
T useMemo<T>(
  T Function() factory,
  List<Object?> dependencies, [
  String? debugLabel,
]) {
  return currentReconciler.useResource(
    (_) => factory(),
    dependencies,
    'useMemo',
    debugLabel,
  );
}

/// Public hook: useCallback
///
/// Returns a memoized callback.
///
/// Example:
/// ```dart
/// final callback = useCallback(() => print(count), [count]);
/// ```
T useCallback<T extends Function>(
  T callback,
  List<Object?> dependencies, [
  String? debugLabel,
]) {
  return currentReconciler.useResource(
    (_) => callback,
    dependencies,
    'useCallback',
    debugLabel,
  );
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
void useEffect(
  EffectCallback effect,
  List<Object?> dependencies, [
  String? debugLabel,
]) {
  currentReconciler.useEffect(
    effect,
    dependencies: dependencies,
    debugLabel: debugLabel,
  );
}

/// Public hook: useContext
///
/// Accepts a context type and returns the current value for that context.
/// The current value is determined by the nearest [ContextProvider<T>] above
/// the calling component in the tree.
///
/// Throws if no provider for the given type is found.
///
/// Example:
/// ```dart
/// final themeContext = createContext(Theme());
/// final theme = useContext(themeContext);
/// ```
T useContext<T>(Context<T> context) {
  return currentReconciler.useContext<T>(context);
}

/// Public hook: useRef
///
/// Returns a mutable ref object whose `.value` property is initialized to the
/// passed argument. The returned object will persist for the full lifetime of
/// the component.
///
/// Example:
/// ```dart
/// final ref = useRef(0);
/// ref.value++;
/// ```
Ref<T> useRef<T>(T initialValue, [String? debugLabel]) {
  return currentReconciler.useRef<T>(initialValue, debugLabel);
}

/// Public hook: useResource
///
/// Creates and manages a resource that requires cleanup.
/// The resource is created synchronously and cleaned up when dependencies
/// change or the component unmounts.
///
/// Example:
/// ```dart
/// useResource((onDispose) {
///   final sub = stream.listen((_) {});
///   onDispose(() => sub.cancel());
///   return sub;
/// }, [stream]);
/// ```
T useResource<T>(
  T Function(void Function(void Function()) onDispose) create,
  List<Object?> keys, [
  String? debugLabel,
]) {
  return currentReconciler.useResource<T>(
    create,
    keys,
    'useResource',
    debugLabel,
  );
}

/// Public hook: useLatestRef
///
/// Returns a [Ref] that always holds the latest value passed to this hook.
/// This is useful for accessing the latest version of a callback or value
/// inside a stable effect or resource without triggering re-execution.
///
/// Example:
/// ```dart
/// final handlerRef = useLatestRef(myHandler);
/// useEffect(() {
///   handlerRef.value(); // Always calls the latest myHandler
/// }, []);
/// ```
Ref<T> useLatestRef<T>(T value, [String? debugLabel]) {
  final ref = useRef(value, debugLabel ?? 'useLatestRef');
  ref.value = value;
  return ref;
}

/// Public hook: useCapture
///
/// Yields a value upwards to the nearest [Capture] boundary matching the given
/// context.
///
/// Example:
/// ```dart
/// useCapture(lightCaptureContext, PointLight(...));
/// ```
void useCapture<T>(Context<T> context, T value) {
  currentReconciler.useCapture<T>(context, value);
}

/// Public hook: useFiber
///
/// Returns the current fiber.
///
/// Example:
/// ```dart
/// final fiber = useFiber();
/// ```
IFiber useFiber() {
  return currentReconciler.useFiber();
}

/// Public hook: useHook
///
/// Returns the current hook.
///
/// Example:
/// ```dart
/// final hook = useHook();
/// ```
HookState useHook([String? debugLabel]) {
  return currentReconciler.useHook(debugLabel);
}

/// Public hook: useProvider
///
/// Returns the current provider.
///
/// Example:
/// ```dart
/// final provider = useProvider();
/// ```
IFiber? useProvider<T>(Context<T> context) {
  return currentReconciler.useProvider(context);
}

/// Public hook: useFuture
///
/// Subscribes to a [Future] and returns its current state.
/// If the [future] instance changes, it will reset to a loading state and
/// drop any unresolved results from the previous future.
///
/// Example:
/// ```dart
/// final asyncState = useFuture(myFuture);
/// ```
AsyncValue<T> useFuture<T>(Future<T> future, [String? debugLabel]) {
  final state = useState<AsyncValue<T>>(
    AsyncLoading<T>(),
    debugLabel != null ? '$debugLabel:state' : 'useFuture:state',
  );

  useEffect(
    () {
      // If the future changed, immediately reset to loading state
      if (state.$1 is! AsyncLoading<T>) {
        state.$2(AsyncLoading<T>());
      }
      var isCancelled = false;

      future
          .then((data) {
            if (!isCancelled) {
              state.$2(AsyncData<T>(data));
            }
          })
          .catchError((error) {
            if (!isCancelled) {
              state.$2(AsyncError<T>(error));
            }
          });

      // Cleanup: If the component unmounts or the future changes,
      // mark the current subscription as cancelled so stale data is ignored.
      return () {
        isCancelled = true;
      };
    },
    [future],
    debugLabel != null ? '$debugLabel:effect' : 'useFuture:effect',
  );

  return state.$1;
}

/// Public hook: useAsync
///
/// Invokes an async [callback] to generate a [Future], and tracks its state.
/// The callback is invoked exactly once, unless the [keys] change.
///
/// Example:
/// ```dart
/// final asyncState = useAsync(() => getUserData(userId), [userId]);
/// ```
AsyncValue<T> useAsync<T>(
  Future<T> Function() callback, [
  List<Object?> keys = const [],
  String? debugLabel,
]) {
  // Generate a stable future, recreating it only if keys change
  final future = useMemo(
    callback,
    keys,
    debugLabel != null ? '$debugLabel:memo' : 'useAsync:memo',
  );

  // Track the state of the stable future
  return useFuture(future, debugLabel);
}

/// Public hook: useOne
///
/// Memoizes a value based on a single dependency, avoiding list allocations.
///
/// Example:
/// ```dart
/// final value = useOne(() => computeValue(x), x);
/// ```
T useOne<T>(T Function() factory, Object? dependency, [String? debugLabel]) {
  return currentReconciler.useOne<T>(factory, dependency, debugLabel);
}

/// Public hook: useVersion
///
/// Returns a version counter that increments when the value changes.
///
/// Example:
/// ```dart
/// final version = useVersion(someValue);
/// ```
int useVersion<T>(T value, [String? debugLabel]) {
  return currentReconciler.useVersion<T>(value, debugLabel);
}

/// Public hook: useCounter
///
/// Returns a stateful counter value and a stable function to increment it.
///
/// Example:
/// ```dart
/// final (count, increment) = useCounter(0);
/// ```
(int, void Function()) useCounter([int initialValue = 0, String? debugLabel]) {
  final (state, dispatch) = useReducer<int, void>(
    (count, _) => count + 1,
    initialValue,
    debugLabel ?? 'useCounter',
  );

  final increment = useCallback(() => dispatch(null), const []);

  return (state, increment);
}


/// Represents the state of an asynchronous operation.
sealed class AsyncValue<T> {
  const AsyncValue();
}

/// Represents an asynchronous operation that has completed successfully with
/// data.
final class AsyncData<T> extends AsyncValue<T> {
  /// The resulting data value of the completed asynchronous operation.
  final T data;

  /// Creates a new successful [AsyncData] instance with [data].
  const AsyncData(this.data);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is AsyncData<T> && data == other.data;

  @override
  int get hashCode => data.hashCode;

  @override
  String toString() => 'AsyncData($data)';
}

/// Represents an asynchronous operation that has completed with an error.
final class AsyncError<T> extends AsyncValue<T> {
  /// The error thrown by the failed asynchronous operation.
  final Object error;

  /// Creates a new failed [AsyncError] instance with [error].
  const AsyncError(this.error);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is AsyncError<T> && error == other.error;

  @override
  int get hashCode => error.hashCode;

  @override
  String toString() => 'AsyncError($error)';
}

/// Represents an asynchronous operation that is currently loading.
final class AsyncLoading<T> extends AsyncValue<T> {
  /// Creates a new [AsyncLoading] instance.
  const AsyncLoading();

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is AsyncLoading<T>;

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() => 'AsyncLoading()';
}
