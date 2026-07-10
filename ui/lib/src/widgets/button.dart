import 'dart:ui';
import 'package:reactor_ui/reactor_ui.dart';

/// Enum representing the interactive states of a [Button] to allow state-based
/// styling in [StyleSheet]s.
enum ButtonState { hovered, pressed, disabled }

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
      activeClasses.add(ButtonState.disabled);
    } else {
      if (pressed) {
        activeClasses.add(ButtonState.pressed);
      } else if (hovered) {
        activeClasses.add(ButtonState.hovered);
      }
    }

    // Provide a default fallback style if no styles are provided by the user
    final defaultStyle = const Style(
      tags: [
        Tag(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          color: Color(0xFF2196F3),
          borderRadius: 4.0,
          textStyle: TextStyle(
            color: Color(0xFFFFFFFF),
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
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
