import 'dart:developer' as developer;
import 'dart:ui' as ui;
import 'package:reactor_core/reactor_core.dart';
import '../../widgets/key.dart';

/// Captures the coordinate bounds and opacity of a Motion element in
/// screen space.
class MotionSnapshot {
  final ui.Rect globalBounds;
  final double opacity;
  final DateTime timestamp;

  const MotionSnapshot({
    required this.globalBounds,
    required this.opacity,
    required this.timestamp,
  });
}

/// A global system registry for caching motion snapshots and tracking active
/// global keys.
class MotionRegistry {
  final Map<GlobalKey, MotionSnapshot> _snapshots = {};
  final Map<GlobalKey, Fiber> _activeFibers = {};

  /// Saves a coordinate snapshot for a given [GlobalKey].
  void saveSnapshot(GlobalKey key, MotionSnapshot snapshot) {
    _snapshots[key] = snapshot;
  }

  /// Retrieves a coordinate snapshot for a given [GlobalKey] (if it exists and
  /// is not stale).
  MotionSnapshot? getSnapshot(GlobalKey key) {
    final snapshot = _snapshots[key];
    if (snapshot == null) return null;

    // Snapshot is stale after 1 second (1000ms)
    if (DateTime.now().difference(snapshot.timestamp).inMilliseconds > 1000) {
      _snapshots.remove(key);
      return null;
    }
    return snapshot;
  }

  /// Clears a snapshot.
  void clearSnapshot(GlobalKey key) {
    _snapshots.remove(key);
  }

  /// Registers an active [GlobalKey] to the current [Fiber] in the tree.
  /// Logs a warning if a duplicate active GlobalKey is encountered.
  void register(GlobalKey key, Fiber fiber) {
    final existing = _activeFibers[key];
    if (existing != null && existing != fiber) {
      developer.log(
        'Warning: Duplicate GlobalKey detected in active tree: $key. '
        'Global keys must be unique to ensure correct Shared Element '
        'Transitions.',
        name: 'reactor.animation',
      );
    }
    _activeFibers[key] = fiber;
  }

  /// Deregisters an active [GlobalKey].
  void unregister(GlobalKey key, Fiber fiber) {
    if (_activeFibers[key] == fiber) {
      _activeFibers.remove(key);
    }
  }

  /// Resets the registry.
  void reset() {
    _snapshots.clear();
    _activeFibers.clear();
  }
}

/// Context provider key for retrieving the active [MotionRegistry].
final motionRegistryContext = createContext<MotionRegistry?>(
  null,
  'MotionRegistry',
);
