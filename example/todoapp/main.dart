import 'package:reactor/reactor.dart';

import 'app.dart';
import 'tui.dart';

void main() {
  final tui = TUI();

  render(App(tui: tui, child: const Text('Hello, World!')));

  tui.runUntilQuit();
}
