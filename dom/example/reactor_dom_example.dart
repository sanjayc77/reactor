import 'package:web/web.dart' as web;
import 'package:reactor_dom/reactor_dom.dart';
import 'package:reactor_core/reactor_core.dart';

typedef CounterAppState = ({int count, void Function(int) setCount});

class CounterApp extends Widget<CounterAppState> {
  const CounterApp();

  @override
  CounterAppState createState() {
    final (count, setCount) = useState(0);
    return (count: count, setCount: setCount);
  }

  @override
  Component build(CounterAppState state) {
    return Div(
      className: 'app-container',
      style: const {
        'padding': '20px',
        'border': '1px solid #ccc',
        'border-radius': '8px',
        'text-align': 'center',
        'font-family': 'sans-serif',
      },
      child: Button(
        label: 'Clicked ${state.count} times',
        style: const {
          'padding': '10px 20px',
          'font-size': '16px',
          'color': 'white',
          'background-color': '#007bff',
          'border': 'none',
          'border-radius': '4px',
          'cursor': 'pointer',
        },
        onClick: (_) => state.setCount(state.count + 1),
      ),
    );
  }
}

void main() {
  final container =
      web.document.getElementById('root') ??
      (web.document.createElement('div')..id = 'root');

  renderDom(const CounterApp(), container);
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
