import 'package:reactor/reactor.dart';

import 'tui.dart';

class App extends Component {
  final TUI tui;
  final Component child;
  const App({required this.tui, required this.child});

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
