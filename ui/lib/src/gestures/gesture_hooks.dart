import 'package:reactor_ui/reactor_ui.dart';

/// Context containing the set of all active hovered fiber IDs.
final hoverContext = createContext<Set<int>>(const {}, 'hoverContext');

/// Context containing the set of all active pressed fiber IDs.
final pressedContext = createContext<Set<int>>(const {}, 'pressedContext');

/// Hook to reactively subscribe to the hover state of the calling component.
///
/// Returns true if this component is currently hovered, false otherwise.
bool useHover() {
  final fiber = useFiber();
  final hoveredSet = useContext(hoverContext);
  return hoveredSet.contains(fiber.id);
}

/// Hook to reactively subscribe to the pressed state of the calling component.
///
/// Returns true if this component is currently pressed, false otherwise.
bool usePressed() {
  final fiber = useFiber();
  final pressedSet = useContext(pressedContext);
  return pressedSet.contains(fiber.id);
}
