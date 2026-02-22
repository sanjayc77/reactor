import 'dart:js_interop';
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
  final readyState = web.document.readyState;
  if (readyState == 'complete' || readyState == 'interactive') {
    _init();
  } else {
    web.document.addEventListener(
      'readystatechange',
      ((web.Event _) {
        final state = web.document.readyState;
        if (state == 'complete' || state == 'interactive') {
          _init();
        }
      }).toJS,
    );
  }
}

bool _initialized = false;
void _init() {
  if (_initialized) return;
  _initialized = true;

  web.Element? container = web.document.getElementById('root');

  if (container == null) {
    container = web.document.createElement('div');
    container.id = 'root';
    web.document.body?.appendChild(container);
  }

  renderDom(const CounterApp(), container);
}
