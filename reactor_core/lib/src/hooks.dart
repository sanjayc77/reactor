import 'capture.dart';
import 'context.dart';
import 'reconciler.dart';

/// A function that cleans up an effect.
typedef EffectCleanup = void Function();

/// A function that performs an effect and optionally returns a cleanup function.
typedef EffectCallback = EffectCleanup? Function();

/// Helper to get the current reconciler or throw.
Reconciler get currentReconciler {
  final reconciler = Reconciler.current;
  if (reconciler == null) {
    throw StateError(
        'Hooks can only be called while a component is rendering.');
  }
  return reconciler;
}

/// A mutable object that persists across renders.
class Ref<T> {
  T value;
  Ref(this.value);
}

/// Public hook: useState
///
/// Returns a stateful value, and a function to update it.
///
/// Example:
/// ```dart
/// final (count, setCount) = useState(0);
/// ```
(T, void Function(T)) useState<T>(T initialState, {Object? id}) {
  return currentReconciler.useState<T>(initialState, id: id);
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
void useEffect(EffectCallback effect, List<Object?> dependencies,
    {Object? id}) {
  currentReconciler.useEffect(effect, dependencies: dependencies, id: id);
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
/// final themeContext = createContext(Theme());
/// final theme = useContext(themeContext);
/// ```
T useContext<T>(Context<T> context, {Object? id}) {
  return currentReconciler.useContext<T>(context, id: id);
}

/// Public hook: useRef
///
/// Returns a mutable ref object whose `.value` property is initialized to the passed argument.
/// The returned object will persist for the full lifetime of the component.
///
/// Example:
/// ```dart
/// final ref = useRef(0);
/// ref.value++;
/// ```
Ref<T> useRef<T>(T initialValue, {Object? id}) {
  return currentReconciler.useRef<T>(initialValue, id: id);
}

/// Public hook: useResource
///
/// Creates and manages a resource that requires cleanup.
/// The resource is created synchronously and cleaned up when dependencies change or the component unmounts.
///
/// Example:
/// ```dart
/// useResource((onDispose) {
///   final sub = stream.listen((_) {});
///   onDispose(() => sub.cancel());
///   return sub;
/// }, [stream]);
/// ```
T useResource<T>(T Function(void Function(void Function()) onDispose) create,
    List<Object?> keys,
    {Object? id}) {
  return currentReconciler.useResource<T>(create, keys, id: id);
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
Ref<T> useLatestRef<T>(T value, {Object? id}) {
  final ref = useRef(value, id: id);
  ref.value = value;
  return ref;
}

/// Public hook: useCapture
///
/// Yields a value upwards to the nearest [Capture] boundary matching the given context.
///
/// Example:
/// ```dart
/// useCapture(lightCaptureContext, PointLight(...));
/// ```
void useCapture<T>(CaptureContext<T> context, T value, {Object? id}) {
  currentReconciler.useCapture<T>(context, value, id: id);
}
