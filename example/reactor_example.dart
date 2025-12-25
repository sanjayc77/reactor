import 'package:reactor/reactor.dart';

class App extends Component {
  final Component child;
  const App(this.child);

  @override
  Component render() {
    return child;
  }
}

class Text extends Component {
  final String text;
  const Text(this.text);

  @override
  Component render() {
    return const Component.empty();
  }

  @override
  String toString() => 'Text($text)';
}

void main() {
  var app = const App(Text('Hello, World!'));
  print('app: ${app.render()}');
}
