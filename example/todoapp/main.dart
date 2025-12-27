import 'package:reactor/reactor.dart';

import 'app.dart';
import 'tui.dart';

void main() {
  final tui = TUI();

  render(
    ContextProvider(
      value: tui,
      child: const App(
        child: Text('Hello, World!'),
      ),
    ),
  );

  tui.runUntilQuit();
}
