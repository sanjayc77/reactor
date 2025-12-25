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
