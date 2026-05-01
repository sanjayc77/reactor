import 'dart:async';
import 'dart:io';

import 'package:dart_console/dart_console.dart';
import 'package:reactor_core/reactor_core.dart' hide Key;

class Terminal {
  final Console console;
  final _inputController = StreamController<Key>.broadcast(sync: true);

  Terminal() : console = Console();

  Stream<Key> get inputStream => _inputController.stream;

  void clear() {
    console.clearScreen();
    console.resetColorAttributes();
  }

  void moveCursor(int r, int c) {
    console.cursorPosition = Coordinate(r, c);
  }

  void write(String text) {
    console.write(text);
  }

  void setStyle({
    bool bold = false,
    bool inverse = false,
    ConsoleColor? fg,
    ConsoleColor? bg,
  }) {
    if (bold) console.setTextStyle(bold: true);

    if (fg != null) console.setForegroundColor(fg);
    if (bg != null) console.setBackgroundColor(bg);
  }

  void resetStyle() {
    console.resetColorAttributes();
  }

  void dispose() {
    _inputController.close();
    console.showCursor();
    stdin.echoMode = true;
    stdin.lineMode = true;
  }

  void runUntilQuit([String quitChar = 'q']) {
    // Setup Raw Mode
    stdin.echoMode = false;
    stdin.lineMode = false;
    console.hideCursor();

    while (true) {
      final key = console.readKey();
      if (key.char == quitChar) {
        clear();
        dispose();
        break;
      }
      _inputController.add(key);
    }
  }
}

// ignore: non_constant_identifier_names
final TerminalContext = createContext<Terminal>(Terminal());
