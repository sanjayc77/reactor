import 'package:meta/meta.dart';

/// The base class for defining UI elements.
///
/// Components are configurations that describe how to produce a UI tree.
/// They are immutable and typically [const].
///
/// Subclasses must implement [render] to return another [Component] that represents
/// the component's structure/children.
///
/// For leaf nodes (that do not have children/structure), render should return [Component.empty()].
///
/// Example:
/// ```dart
/// class MyComponent extends Component {
///   final String name;
///   const MyComponent(this.name);
///
///   @override
///   Component render() {
///     // Composition
///     return AnotherComponent();
///   }
/// }
/// ```
@immutable
abstract class Component {
  const Component();

  /// Returns a special empty component used for leaf nodes.
  const factory Component.empty() = _EmptyComponent;

  /// Returns the child component structure.
  Component render();
}

class _EmptyComponent extends Component {
  const _EmptyComponent();

  @override
  Component render() {
    return this; // Should strictly not be called or handled by reconciler as recursive stop
  }

  @override
  String toString() => 'Component.empty()';
}
