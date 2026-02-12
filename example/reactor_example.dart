import 'package:reactor/reactor.dart';

class App extends Component {
  final Component child;
  const App(this.child);

  @override
  Iterable<Component>? render() {
    return child;
  }
}

class Text extends Component {
  final String text;
  const Text(this.text);

  @override
  Iterable<Component>? render() {
    return null;
  }

  @override
  String toString() => 'Text($text)';
}

abstract class State {
  const State();
  State create();
}

abstract class Widget<T extends State> extends Component {
  const Widget();

  T createState();

  Component build(T state);

  @override
  Component render() {
    T state = createState()..create();
    return build(state);
  }
}

class Button extends Widget<ButtonState> {
  const Button();

  @override
  ButtonState createState() => ButtonState();

  @override
  Component build(ButtonState state) {
    return Text('Button ${state.count}');
  }
}

class ButtonState implements State {
  late int count;
  late Function(int) setCount;

  @override
  ButtonState create() {
    final (count, setCount) = useState<int>(0);
    this.count = count;
    this.setCount = setCount;
    return this;
  }
}

void main() {
  // var app = const App(Text('Hello, World!'));
  var app = const App(Button());
  render(app);
  // print('app: ${app.render()}');
}
