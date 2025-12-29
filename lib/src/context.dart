import 'component.dart';

/// A key for a context value.
///
/// Use [createContext] to create a new [Context] object.
class Context<T> {
  final T defaultValue;

  const Context(this.defaultValue);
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
