import 'package:reactor/reactor.dart';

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
///   Element render() {
///     // Returns an Element describing this component's output
///     return Element(null, [Text('Hello World')], 'MyApp');
///   }
/// }
///
/// void main() {
///   render(const MyApp());
/// }
/// ```
void render(Component rootComponent) {}
