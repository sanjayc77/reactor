import 'package:reactor/reactor.dart';

class App extends Component {
  final Component child;
  const App(this.child);

  @override
  RenderResult render() {
    return child;
  }
}

class Text extends Component {
  final String text;
  const Text(this.text);

  @override
  RenderResult render() {
    return null;
  }

  @override
  String toString() => 'Text($text)';
}

void main() {
  var app = App(Text('Hello, World!'));
  print('app: ${app.render()}');
}
