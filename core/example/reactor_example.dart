import 'package:reactor_core/reactor_core.dart';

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

typedef ButtonState = ({int count, Function(int) setCount});

class Button extends Widget<ButtonState> {
  const Button();

  @override
  ButtonState createState() {
    final (count, setCount) = useState<int>(0);
    return (count: count, setCount: setCount);
  }

  @override
  Component build(ButtonState state) {
    return Text('Button ${state.count}');
  }
}

void main() {
  final user = ('Alice', 30);
  print(user); // Output: (Alice, 30)

  // var app = const App(Text('Hello, World!'));
  var app = const App(Button());
  render(app);
  // print('app: ${app.render()}');
}
