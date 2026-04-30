import 'package:reactor_core/reactor_core.dart';

import 'app.dart';
import 'terminal.dart';

void main() {
  final terminal = Terminal();

  render(
    ContextProvider(
      context: TerminalContext,
      value: terminal,
      children: const App(),
    ),
  );

  terminal.runUntilQuit();
}
