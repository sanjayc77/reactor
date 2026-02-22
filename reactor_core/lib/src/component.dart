import 'package:meta/meta.dart';

/// The base class for defining UI elements.
///
/// Components are configurations that describe how to produce a UI tree.
/// They are immutable and typically [const].
///
/// Subclasses must implement [render] to return another [Component] that represents
/// the component's structure/children.
///
/// For leaf nodes (that do not have children/structure), render should return [null].
///
/// Example:
/// ```dart
/// class MyComponent extends Component {
///   final String name;
///   const MyComponent(this.name);
///
///   @override
///   Iterable<Component>? render() {
///     // Composition
///     return AnotherComponent();
///   }
/// }
/// ```
@immutable
abstract class Component extends Iterable<Component> {
  const Component();

  @override
  Iterator<Component> get iterator => [this].iterator;

  @override
  String toString() => '$runtimeType';

  /// Returns the child component structure.
  ///
  /// Allowed return types:
  /// - [Component] (which is an Iterable of length 1)
  /// - [Iterable<Component>] (e.g. strict List)
  /// - [null] (for leaf nodes)
  Iterable<Component>? render();
}

/// [Widget] is a [Component] that allows separation of state creation using [createState]
/// and a [build] method that renders using the created state.
///
/// It provides a Flutter-like [Widget] class that allows composing UI using the [build] method.
///
/// Example:
/// ```dart
/// typedef ButtonState = ({int count, Function(int) setCount});
///
/// class Button extends Widget<ButtonState> {
///   const Button();
///
///   @override
///   ButtonState createState() {
///     final (count, setCount) = useState<int>(0);
///     return (count: count, setCount: setCount);
///   }
///
///   @override
///   Component build(ButtonState state) {
///     return Text('Button ${state.count}');
///   }
/// }
/// ```
@immutable
abstract class Widget<T> extends Component {
  const Widget();

  /// Creates the state for this widget.
  T createState();

  /// Builds the component structure using the given state. Override this method.
  Component build(T state);

  /// Returns the child component structure by calling [build].
  /// Don't override this method.
  @override
  Component? render() {
    T state = createState();
    return build(state);
  }
}
