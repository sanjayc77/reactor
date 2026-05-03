import 'package:reactor_core/reactor_core.dart';

import 'app.dart';
import 'terminal.dart';

void main() {
  final terminal = Terminal();

  reconcile(
    ContextProvider(
      context: TerminalContext,
      value: terminal,
      child: const App(),
    ),
  );

  terminal.runUntilQuit();
}
