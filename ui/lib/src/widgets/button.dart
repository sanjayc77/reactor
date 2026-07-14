import 'dart:ui';
import 'package:reactor_ui/reactor_ui.dart';

/// Pre-declared [StyleClass] tokens for the interactive states of a [Button].
///
/// Add these to a [StyleSheet] to apply state-dependent styles:
/// ```dart
/// {
///   myBtn: const Style(background: Color(0xFF2196F3)),
///   myBtn & buttonHovered: const Style(background: Color(0xFF1976D2)),
///   myBtn & buttonPressed: const Style(background: Color(0xFF0D47A1)),
/// }
/// ```
const buttonHovered = StyleClass('button', pseudo: 'hovered');
const buttonPressed = StyleClass('button', pseudo: 'pressed');
const buttonDisabled = StyleClass('button', pseudo: 'disabled');

/// A standard interactive button component whose visuals are driven by the
/// active [StyleSheet].
///
/// It wraps a [Box] in a [GestureDetector] to handle press interactions.
class Button extends Widget {
  final String label;
  final void Function()? onPressed;

  const Button({
    super.key,
    super.classes,
    super.styles,
    required this.label,
    this.onPressed,
  });

  @override
  get props => (label, onPressed, classes, styles);

  @override
  Component? build() {
    final hovered = useHovered();
    final pressed = usePressed();

    final activeClasses = <Object>[];
    if (classes != null) {
      activeClasses.addAll(classes!);
    }

    // Append dynamic state classes
    if (onPressed == null) {
      activeClasses.add(buttonDisabled);
    } else {
      if (pressed) {
        activeClasses.add(buttonPressed);
      } else if (hovered) {
        activeClasses.add(buttonHovered);
      }
    }

    // Provide a default fallback style if no styles are provided by the user
    final defaultStyle = const Style(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      background: Color(0xFF2196F3),
      borderRadius: 4.0,
      textStyle: TextStyle(
        color: Color(0xFFFFFFFF),
        fontSize: 14,
        fontWeight: FontWeight.bold,
      ),
    );

    // Merge styles: defaultStyle + (widget's inline style)
    // This allows the user's classes, ID, or inline styles to override
    // the default.
    final mergedStyle = defaultStyle + (styles ?? const Style());

    return GestureDetector(
      onTap: onPressed,
      child: Box(
        classes: activeClasses,
        styles: mergedStyle,
        child: Text(label),
      ),
    );
  }
}
