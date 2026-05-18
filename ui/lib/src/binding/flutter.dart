// ignore_for_file: depend_on_referenced_packages
import 'package:flutter/widgets.dart';
import 'package:flutter/foundation.dart' as foundation;

/// The Flutter implementation of the Reactor binding.
class ReactorBinding extends WidgetsFlutterBinding {
  static WidgetsBinding ensureInitialized() {
    try {
      WidgetsBinding.instance;
    } catch (e) {
      ReactorBinding();
    }
    return WidgetsBinding.instance;
  }

  @override
  Future<void> performReassemble() async {
    await super.performReassemble();
    for (final listener in _reassembleListeners) {
      listener();
    }
  }

  static final List<void Function()> _reassembleListeners = [];
  static void addReassembleListener(void Function() listener) {
    _reassembleListeners.add(listener);
  }
}

/// Initializes the Reactor binding in a Flutter context.
void ensureInitialized() => ReactorBinding.ensureInitialized();

/// Adds a reassemble listener in a Flutter context.
void addReassembleListener(void Function() listener) =>
    ReactorBinding.addReassembleListener(listener);

/// The kDebugMode value from the Flutter foundation package.
const bool kDebugMode = foundation.kDebugMode;
