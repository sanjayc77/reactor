import 'package:reactor/reactor.dart';

import 'tui.dart';

class App extends Component {
  final Component child;
  const App({required this.child});

  @override
  Iterable<Component>? render() {
    // ignore: unused_local_variable
    final tui = useContext<TUI>();
    // For now, we just consume it to verify standard compliance.
    // In a real app, we might check tui.inputStream or similar.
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
