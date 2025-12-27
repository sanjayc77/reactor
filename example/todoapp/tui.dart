import 'dart:async';
import 'dart:io';

import 'package:dart_console/dart_console.dart';

class TUI {
  final Console console;
  final _inputController = StreamController<Key>.broadcast();

  TUI() : console = Console();

  Stream<Key> get inputStream => _inputController.stream;

  void runUntilQuit([String quitChar = 'q']) {
    // Setup Raw Mode
    stdin.echoMode = false;
    stdin.lineMode = false;
    while (true) {
      final key = console.readKey();
      if (key.char == quitChar) {
        console.clearScreen();
        console.resetColorAttributes();
        console.showCursor();
        stdin.echoMode = true;
        stdin.lineMode = true;
        _inputController.close();
        break;
      }
      _inputController.add(key);
    }
  }
}
