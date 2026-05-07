import 'package:reactor_core/reactor_core.dart';

/// A key representing a specific boundary for capturing values yielded
/// upstream.
///
/// Use [createCaptureContext] to create a new [CaptureContext] object.
class CaptureContext<T> {
  final T? defaultValue;
  final String? debugName;

  const CaptureContext({this.defaultValue, this.debugName});
}

/// Creates a [CaptureContext] object.
///
/// This context is used in combination with the [Capture] component to
/// establish a boundary that intercepts values yielded by [useCapture] in
/// descendant components.
CaptureContext<T> createCaptureContext<T>(
    {T? defaultValue, String? debugName}) {
  return CaptureContext<T>(
    defaultValue: defaultValue,
    debugName: debugName,
  );
}

/// A structural component that establishes a boundary to catch values yielded
/// by descendant components using [useCapture].
///
/// The [Capture] component reduces all intercepted values into a List and
/// invokes the [then] callback to dynamically generate its continuation UI
/// elements based on the gathered values.
class Capture<T> extends Component {
  /// The capture identity to listen for.
  final CaptureContext<T> context;

  /// The subtree from which to capture values.
  final Component child;

  /// The callback invoked with the gathered values, returning the
  /// continuation UI.
  final Iterable<Component>? Function(List<T> values) then;

  const Capture({
    required this.context,
    required this.child,
    required this.then,
  });

  /// Internal helper to allow the Reconciler to cast dynamic lists.
  Iterable<Component>? executeThen(List<dynamic> dynamicValues) {
    return then(dynamicValues.cast<T>().toList(growable: false));
  }

  @override
  Iterable<Component>? render() {
    // The main render pass just returns the child to traverse downwards.
    // The Reconciler intercepts this component specifically during the upward
    // _completeWork traversal to evaluate the [then] callback and generate
    // the continuation.
    return [child];
  }
}
