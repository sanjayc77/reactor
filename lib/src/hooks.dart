import 'context.dart';
import 'reconciler.dart';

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
  return Reconciler.instance.useState<T>(initialState);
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
  Reconciler.instance.useEffect(effect, dependencies);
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
T useContext<T>(Context<T> context) {
  return Reconciler.instance.useContext<T>(context);
}

/// Creates a [Context] object with a default value.
///
/// The default value is returned by [useContext] when there is no matching
/// [ContextProvider] above the component in the tree.
Context<T> createContext<T>(T defaultValue) {
  return Context<T>(defaultValue);
}
