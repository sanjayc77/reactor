import 'package:reactor_core/reactor_core.dart';
import '../../services/host.dart';

/// An interface for objects that need to receive frame ticks.
abstract class MotionTicker {
  void tick(Duration elapsed);
}

/// Coordinates ticking for all active tickers and schedules frames on the
/// [Host].
class MotionDriver {
  final Host host;
  final Set<MotionTicker> _tickers = {};
  bool _isTicking = false;
  Duration? _startTime;

  MotionDriver(this.host);

  /// The elapsed duration of the current ticking sequence.
  Duration get currentElapsed {
    final start = _startTime;
    if (start == null) return Duration.zero;
    return host.lastFrameTime - start;
  }

  /// Registers a ticker to receive time updates.
  void addTicker(MotionTicker ticker) {
    if (_tickers.add(ticker)) {
      _startIfNeeded();
    }
  }

  /// Deregisters a ticker.
  void removeTicker(MotionTicker ticker) {
    if (_tickers.remove(ticker)) {
      _stopIfEmpty();
    }
  }

  void _startIfNeeded() {
    if (!_isTicking && _tickers.isNotEmpty) {
      _isTicking = true;
      _startTime = host.lastFrameTime;
      host.addFrameCallback(_onTick);
      host.requestUpdate();
    }
  }

  void _stopIfEmpty() {
    if (_isTicking && _tickers.isEmpty) {
      _isTicking = false;
      host.removeFrameCallback(_onTick);
      _startTime = null;
    }
  }

  void _onTick(Duration duration) {
    if (!_isTicking) return;

    _startTime ??= duration;
    final elapsed = duration - _startTime!;

    // Iterate over copy to prevent issues if tickers modify the set during tick
    final activeTickers = List<MotionTicker>.from(_tickers);
    for (final ticker in activeTickers) {
      ticker.tick(elapsed);
    }

    if (_tickers.isNotEmpty) {
      host.requestUpdate();
    } else {
      _stopIfEmpty();
    }
  }

  /// Disposes of the driver, clean up callbacks.
  void dispose() {
    _tickers.clear();
    _stopIfEmpty();
  }
}

/// Context provider key for retrieving the active [MotionDriver].
final motionDriverContext = createContext<MotionDriver?>(null, 'MotionDriver');

/// A hook that invokes a callback on every frame tick of the [MotionDriver].
/// Auto-registers and cleans up the ticker when the component unmounts.
///
/// If [once] is true, the callback is invoked exactly once on the next frame
/// tick. To schedule subsequent ticks on-demand, include trigger variables in
/// [dependencies].
void useFrame(
  void Function(Duration) callback, {
  bool active = true,
  bool once = false,
  List<Object?> dependencies = const [],
}) {
  final driver = useContext(motionDriverContext);
  if (driver == null) return;

  final fiber = useFiber() as Fiber;
  final callbackRef = useRef(callback);
  callbackRef.value = callback;

  useResource(
    (dispose) {
      if (!active) return null;

      late final MotionTicker ticker;
      ticker = _HookTicker((elapsed) {
        callbackRef.value(elapsed);
        if (once) {
          driver.removeTicker(ticker);
        } else {
          fiber.markAsDirty();
        }
      });
      driver.addTicker(ticker);
      dispose(() {
        driver.removeTicker(ticker);
      });
    },
    [driver, active, once, ...dependencies],
    'useFrame',
  );
}

class _HookTicker implements MotionTicker {
  final void Function(Duration) onTick;
  _HookTicker(this.onTick);

  @override
  void tick(Duration elapsed) => onTick(elapsed);
}
