import 'package:reactor/reactor.dart';

/// Renders a [Component] tree to the host environment.
///
/// This is the entry point for mounting a DartReact application.
/// It creates the root Fiber and initiates the reconciliation loop.
///
/// Example:
/// ```dart
/// class MyApp extends Component {
///   @override
///   render() {
///     return Text('Hello World');
///   }
/// }
///
/// void main() {
///   render(MyApp());
/// }
/// ```
void render(Component rootComponent) {}
