import 'package:reactor_ui/reactor_ui.dart';

/// Context containing the set of all active hovered fiber IDs.
final hoverContext = createContext<Set<int>>(const {}, 'hoverContext');

/// Context containing the set of all active pressed fiber IDs.
final pressedContext = createContext<Set<int>>(const {}, 'pressedContext');

/// Context containing the set of all tapped fiber IDs in the current frame.
final tappedContext = createContext<Set<int>>(const {}, 'tappedContext');

/// Hook to reactively subscribe to the hover state of the calling component.
///
/// Returns true if this component is currently hovered, false otherwise.
bool useHovered() {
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

/// Hook to reactively subscribe to the tapped state of the calling component.
///
/// Returns true for one frame if this component was tapped, false otherwise.
bool useTapped() {
  final fiber = useFiber();
  final tappedSet = useContext(tappedContext);
  return tappedSet.contains(fiber.id);
}
