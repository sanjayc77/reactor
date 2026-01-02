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
void useEffect(EffectCallback effect, List<Object> dependencies, {Object? id}) {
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
