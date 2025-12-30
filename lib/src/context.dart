import 'component.dart';

/// A key for a context value.
///
/// Use [createContext] to create a new [Context] object.
class Context<T> {
  final T defaultValue;

  const Context(this.defaultValue);
}

/// Creates a [Context] object with a default value.
///
/// The default value is returned by [useContext] when there is no matching
/// [ContextProvider] above the component in the tree.
Context<T> createContext<T>(T defaultValue) {
  return Context<T>(defaultValue);
}

/// A component that provides a value for a specific [Context] to its descendants.
class ContextProvider<T> extends Component {
  final T value;
  final Context<T> context;
  final Component child;

  const ContextProvider({
    required this.context,
    required this.value,
    required this.child,
  });

  @override
  Iterable<Component>? render() {
    return [child];
  }
}
