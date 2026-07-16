import 'dart:ui' as ui;
import 'package:flutter/widgets.dart' show WidgetsFlutterBinding;
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_edit/reactor_edit.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  render(const FormsApp());
}

class FormsApp extends Component {
  const FormsApp({super.key});

  @override
  Iterable<Component>? render() {
    final (controlledVal, setControlledVal) = useState(
      const EditorStateSnapshot(
        text: 'UPPERCASE ONLY',
        selectionBase: 14,
        selectionExtent: 14,
      ),
    );

    // Default container styling using Style
    final containerStyle = const Style(
      padding: EdgeInsets.all(32.0),
      background: ui.Color(0xFFFFFFFF), // White container background
      borderRadius: 12.0,
      width: 480.0,
    );

    final inputStyle = const Style(
      background: ui.Color(0xFFF9FAFB),
      borderRadius: 6.0,
      border: Border(
        top: BorderSide(color: ui.Color(0xFFD1D5DB), width: 1.0),
        bottom: BorderSide(color: ui.Color(0xFFD1D5DB), width: 1.0),
        left: BorderSide(color: ui.Color(0xFFD1D5DB), width: 1.0),
        right: BorderSide(color: ui.Color(0xFFD1D5DB), width: 1.0),
      ),
      textStyle: TextStyle(fontSize: 16, color: ui.Color(0xFF111827)),
    );

    return Box(
      color: const ui.Color(
        0xFFF3F4F6,
      ), // Cool light gray background for the full viewport
      child: Center(
        child: Box(
          styles: containerStyle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Box(
                styles: Style(
                  textStyle: TextStyle(
                    fontSize: 24,
                    fontWeight: ui.FontWeight.bold,
                    color: ui.Color(0xFF111827),
                  ),
                ),
                child: Text('Reactor Text Input Form'),
              ),

              const SizedBox(height: 24),

              // Field 1: Uncontrolled
              const Box(
                styles: Style(
                  textStyle: TextStyle(
                    fontSize: 14,
                    fontWeight: ui.FontWeight.bold,
                    color: ui.Color(0xFF374151),
                  ),
                ),
                child: Text('Uncontrolled Text Field'),
              ),
              const SizedBox(height: 8),
              Box(
                styles: inputStyle,
                child: TextEdit(
                  initialText: 'Hello from Reactor!',
                  style: const TextStyle(fontSize: 16.0),
                ),
              ),

              const SizedBox(height: 16),

              // Field 2: Another Uncontrolled Field (to test focus handshakes)
              const Box(
                styles: Style(
                  textStyle: TextStyle(
                    fontSize: 14,
                    fontWeight: ui.FontWeight.bold,
                    color: ui.Color(0xFF374151),
                  ),
                ),
                child: Text('Secondary Uncontrolled Field'),
              ),
              const SizedBox(height: 8),
              Box(
                styles: inputStyle,
                child: TextEdit(
                  initialText: 'Focus on me to type here.',
                  style: const TextStyle(fontSize: 16.0),
                ),
              ),

              const SizedBox(height: 16),

              // Field 3: Controlled Field (with Uppercase Transformation)
              const Box(
                styles: Style(
                  textStyle: TextStyle(
                    fontSize: 14,
                    fontWeight: ui.FontWeight.bold,
                    color: ui.Color(0xFF374151),
                  ),
                ),
                child: Text('Controlled Uppercase Field'),
              ),
              const SizedBox(height: 8),
              Box(
                styles: inputStyle,
                child: TextEdit(
                  value: controlledVal,
                  style: const TextStyle(fontSize: 16.0),
                  onChanged: (nextState) {
                    final upperText = nextState.text.toUpperCase();
                    setControlledVal(nextState.copyWith(text: upperText));
                  },
                ),
              ),

              const SizedBox(height: 24),

              const Box(
                styles: Style(
                  textStyle: TextStyle(
                    fontSize: 12,
                    color: ui.Color(0xFF6B7280),
                    height: 1.5,
                  ),
                ),
                child: Text(
                  'Instructions:\n'
                  '• Tap on any text field to focus it.\n'
                  '• Type or edit text. Use Left/Right arrows and Backspace.\n'
                  '• Tap on the gray background area to unfocus all fields.',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
