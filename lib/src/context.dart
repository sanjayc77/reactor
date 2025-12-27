import 'component.dart';

/// A component that provides a value to its descendants via [useContext].
class ContextProvider<T> extends Component {
  final T value;
  final Component child;

  const ContextProvider({
    required this.value,
    required this.child,
  });

  @override
  Iterable<Component>? render() {
    return child;
  }
}
