import 'dart:async';
import 'package:reactor_core/reactor_core.dart';

/// Hook to toggle caret/cursor visibility on a periodic timer, with a solid
/// state during active typing/navigation.
///
/// Returns true if the caret should currently be painted, false otherwise.
/// Toggles visibility at ~530ms intervals when [active] is true.
/// Resets to visible immediately whenever [resetToken] changes (e.g. on
/// keypress), staying solid until typing stops.
bool useCaretBlink({required bool active, required Object? resetToken}) {
  final (visible, setVisible) = useState(true);
  final visibleRef = useRef(visible);
  visibleRef.value = visible;

  // Detect change in resetToken inline during render to avoid 1-frame
  // effect lag
  final lastTokenRef = useRef(resetToken);

  bool isReset = false;
  if (lastTokenRef.value != resetToken) {
    lastTokenRef.value = resetToken;
    isReset = true;
  }

  useEffect(() {
    if (!active) {
      setVisible(true);
      return null;
    }

    setVisible(true);
    visibleRef.value = true;

    Timer? periodicTimer;
    final delayTimer = Timer(const Duration(milliseconds: 500), () {
      setVisible(false);
      visibleRef.value = false;

      periodicTimer = Timer.periodic(const Duration(milliseconds: 530), (_) {
        final next = !visibleRef.value;
        visibleRef.value = next;
        setVisible(next);
      });
    });

    return () {
      delayTimer.cancel();
      periodicTimer?.cancel();
    };
  }, [active, resetToken]);

  return active && (isReset || visible);
}
