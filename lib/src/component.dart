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
///   final String name;
///   const MyComponent(this.name);
///
///   @override
///   render() {
///     return Text("Hello, $name");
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

  /// Describes the part of the UI represented by this component.
  ///
  /// The [render] method should be pure, meaning it should not modify component state,
  /// return the same result each time it's invoked, and not directly interact with the host.
  /// To perform side effects, use `useEffect`.
  ///
  /// Returns:
  /// - [Component] (Single child)
  /// - `List<Component>` (Multiple children)
  /// - `null` (Leaf or no output)
  RenderResult render();
}

/// The result of a component's render method. Can be a single component, a list of components, or null.
typedef RenderResult = Iterable<Component>?;
