import 'package:meta/meta.dart';

/// A node in the rendered UI tree.
///
/// This class holds the resolved properties and children for a part of the UI.
/// It is typically produced by invoking [Component.render].
///
/// It should be treated as an immutable data structure used by the reconciler.
@immutable
class Element {
  final Map<Symbol, Object>? props;
  final List<Component> children;
  final String displayName;

  const Element(
      [this.props, this.children = const [], this.displayName = 'Element']);

  const Element.empty([this.displayName = 'Element'])
      : props = null,
        children = const [];

  @override
  String toString() => '$displayName(props: $props, children: $children)';
}

/// The base class for defining UI elements.
///
/// Components are configurations that describe how to produce an [Element] tree.
///
/// Subclasses must implement [render] to return an [Element] that represents
/// the component's structure.
///
/// Example:
/// ```dart
/// class MyComponent extends Component {
///   final String name;
///   const MyComponent(this.name);
///
///   @override
///   Element render() {
///     return Element(
///       {#name: name},
///       [],
///       'MyComponent',
///     );
///   }
/// }
/// ```
abstract class Component {
  const Component();

  Element render();
}
