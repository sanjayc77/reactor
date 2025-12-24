import 'package:reactor/reactor.dart';

class App extends Component {
  final Component child;
  const App(this.child);

  @override
  Element render() {
    return Element({#child: child}, [child], 'App');
  }
}

class Text extends Component {
  final String text;
  const Text(this.text);

  @override
  Element render() {
    return Element({#text: text}, [], 'Text');
  }

  @override
  String toString() => 'Text($text)';
}

void main() {
  var app = App(Text('Hello, World!'));
  print('app: ${app.render()}');
}
