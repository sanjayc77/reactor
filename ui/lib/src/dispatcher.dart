import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import 'binding/binding.dart' as binding;

/// Renders a [Component] tree into the specified [view].
///
/// If no [view] is provided, the implicit primary view is used.
Renderer render(Component app, [ui.FlutterView? view]) {
  final targetView = view ?? ui.PlatformDispatcher.instance.implicitView;
  if (targetView == null) {
    throw StateError('No view available to render into.');
  }

  final renderer = Renderer(
    app,
    view: targetView,
    onNeedUpdate: () => Dispatcher.instance.requestUpdate(),
    onDispose: () => Dispatcher.instance.unregister(targetView.viewId),
  );

  Dispatcher.instance.register(renderer);
  return renderer;
}

/// Orchestrates multiple [Renderer] sessions across different
/// [ui.FlutterView]s.
class Dispatcher {
  static final Dispatcher instance = Dispatcher._();
  Dispatcher._();

  /// Resets the dispatcher state. Internal use only for tests.
  void reset() {
    _teardownListeners();
    _renderers.clear();
  }

  final Map<int, Renderer> _renderers = {};

  /// Registers a new [Renderer] session.
  void register(Renderer renderer) {
    final first = _renderers.isEmpty;
    _renderers[renderer.view.viewId] = renderer;

    if (first) {
      _setupListeners();
    }
  }

  /// Unregisters a [Renderer] session by its [viewId].
  void unregister(int viewId) {
    _renderers.remove(viewId);

    if (_renderers.isEmpty) {
      _teardownListeners();
    }
  }

  /// Requests a frame from the platform dispatcher.
  void requestUpdate() {
    ui.PlatformDispatcher.instance.scheduleFrame();
  }

  void _setupListeners() {
    ui.PlatformDispatcher.instance.onBeginFrame = _handleBeginFrame;
    ui.PlatformDispatcher.instance.onMetricsChanged = _handleMetricsChanged;
    ui.PlatformDispatcher.instance.onPointerDataPacket =
        _handlePointerDataPacket;

    if (binding.kDebugMode) {
      binding.addReassembleListener(_handleReassemble);
    }
  }

  void _handleReassemble() {
    for (final renderer in _renderers.values) {
      renderer.reassemble();
    }
  }

  void _teardownListeners() {
    ui.PlatformDispatcher.instance.onBeginFrame = null;
    ui.PlatformDispatcher.instance.onMetricsChanged = null;
    ui.PlatformDispatcher.instance.onPointerDataPacket = null;
    // Note: reassemble listeners are currently static and don't support removal
    // in the binding implementation, but Dispatcher only registers once.
  }

  void _handleBeginFrame(Duration duration) {
    // We iterate over a copy of the values to avoid concurrent modification
    // if a renderer is disposed during reconciliation.
    for (final renderer in List<Renderer>.from(_renderers.values)) {
      if (renderer.reconciler.needsReconcile) {
        renderer.reconcile();
      }
    }
  }

  void _handleMetricsChanged() {
    for (final renderer in _renderers.values) {
      renderer.metrics.update(
        physicalSize: renderer.view.physicalSize,
        devicePixelRatio: renderer.view.devicePixelRatio,
      );
    }
  }

  void _handlePointerDataPacket(ui.PointerDataPacket packet) {
    for (final data in packet.data) {
      final renderer = _renderers[data.viewId];
      if (renderer != null) {
        // Future: Dispatch to renderer's specific hit-tester.
      }
    }
  }
}

/// Holds metrics for a [ui.FlutterView] and notifies listeners when they
/// change.
class ViewMetrics {
  ui.Size _physicalSize;
  double _devicePixelRatio;
  final Set<void Function()> _listeners = {};

  ViewMetrics({
    required ui.Size physicalSize,
    required double devicePixelRatio,
  })  : _physicalSize = physicalSize,
        _devicePixelRatio = devicePixelRatio;

  ui.Size get physicalSize => _physicalSize;
  double get devicePixelRatio => _devicePixelRatio;

  BoxConstraints get constraints =>
      BoxConstraints.tight(_physicalSize / _devicePixelRatio);

  void addListener(void Function() listener) => _listeners.add(listener);
  void removeListener(void Function() listener) => _listeners.remove(listener);

  void update({
    required ui.Size physicalSize,
    required double devicePixelRatio,
  }) {
    if (physicalSize != _physicalSize ||
        devicePixelRatio != _devicePixelRatio) {
      _physicalSize = physicalSize;
      _devicePixelRatio = devicePixelRatio;

      for (final listener in List.from(_listeners)) {
        listener();
      }
    }
  }
}
