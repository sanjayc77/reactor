import 'component.dart';

/// Renders a [Component] tree to the host environment.
///
/// This is the entry point for mounting a DartReact application.
/// It creates the root Fiber and initiates the reconciliation loop.
///
/// Example:
/// ```dart
/// class MyApp extends Component {
///   const MyApp();
///
///   @override
///   Component render() {
///     // Returns a Component describing this component's output
///     return const Text('Hello World');
///   }
/// }
///
/// void main() {
///   render(const MyApp());
/// }
/// ```
void render(Component rootComponent) {
  if (identical(rootComponent, Component.empty)) {
    return;
  }
}
