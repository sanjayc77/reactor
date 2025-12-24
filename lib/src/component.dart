import 'package:meta/meta.dart';

/// The base class for all components in the library.
///
/// Components are the building blocks of the UI. They describe what the UI should look like.
///
/// Subclasses must implement the [render] method to return the component's output.
///
/// Example:
/// ```dart
/// class MyComponent extends Component {
///   const MyComponent([
///     Map<Symbol, Object>? props,
///     List<Component> children = const [],
///   ]) : super(props, children);
///
///   String get name => props![#name] as String;
///
///   @override
///   render() {
///     return [Text("Hello, $name")];
///   }
/// }
///
/// void main() {
///   render(const MyComponent({#name: 'World'}));
/// }
/// ```
@immutable
abstract class Component {
  final Map<Symbol, Object>? props;
  final List<Component> children;

  const Component([this.props, this.children = const []]);

  @override
  String toString() => '$runtimeType';

  /// Describes the part of the UI represented by this component.
  ///
  /// The [render] method should be pure, meaning it should not modify component state,
  /// return the same result each time it's invoked, and not directly interact with the host.
  /// To perform side effects, use `useEffect`.
  ///
  /// Returns:
  /// - [Component] (Single child)
  /// - `List<Component>` (Multiple children)
  /// - [] (Leaf or no output)
  List<Component> render() => children;
}
