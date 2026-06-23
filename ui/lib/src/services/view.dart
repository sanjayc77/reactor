import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import 'host.dart';
import '../system/host_system.dart';
import '../system/layout_system.dart';
import '../system/event_system.dart';

/// Context for accessing the current [View] instance.
final viewContext = createContext<View?>(null, 'ViewContext');

/// A wrapper around [ui.FlutterView] that provides testability and manages
/// layout metrics.
class View {
  final int viewId;
  final ui.FlutterView? _flutterView;
  ui.Size _physicalSize;
  double _devicePixelRatio;
  final Set<void Function()> _listeners = {};
  final Set<void Function()> _layoutListeners = {};

  /// The callback that dispatches pointer data to the [EventSystem].
  void Function(ui.PointerData)? pointerDispatcher;

  Renderer? _renderer;
  Renderer get renderer {
    final r = _renderer;
    if (r == null) {
      throw StateError('View is not mounted.');
    }
    return r;
  }

  View({
    required this.viewId,
    required ui.Size physicalSize,
    required double devicePixelRatio,
    ui.FlutterView? flutterView,
  }) : _physicalSize = physicalSize,
       _devicePixelRatio = devicePixelRatio,
       _flutterView = flutterView;

  ui.Size get physicalSize => _flutterView?.physicalSize ?? _physicalSize;

  double get devicePixelRatio =>
      _flutterView?.devicePixelRatio ?? _devicePixelRatio;

  BoxConstraints get constraints =>
      BoxConstraints.tight(physicalSize / devicePixelRatio);

  void addListener(void Function() listener) => _listeners.add(listener);
  void removeListener(void Function() listener) => _listeners.remove(listener);

  void addLayoutListener(void Function() listener) =>
      _layoutListeners.add(listener);
  void removeLayoutListener(void Function() listener) =>
      _layoutListeners.remove(listener);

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

  void mount(Component app, {bool debug = true, required Host host}) {
    if (_renderer != null) {
      throw StateError('View is already mounted.');
    }
    final renderer = Renderer(
      app,
      view: this,
      host: host,
      onNeedUpdate: () => host.requestUpdate(),
      onDispose: () => host.unregister(viewId),
      debug: debug,
    );
    host.register(renderer);
    _renderer = renderer;
  }

  void unmount() {
    _renderer?.dispose();
    _renderer = null;
    _layout = null;
    _backgroundTextureId = null;
  }

  Component createRoot(Component app, Host host) {
    return HostSystem(
      host: host,
      child: ContextProvider<View?>(
        context: viewContext,
        value: this,
        child: AnimationSystem(
          host: host,
          child: EventSystem(
            view: this,
            child: LayoutSystem(
              view: this,
              child: OverlaySystem(child: app),
            ),
          ),
        ),
      ),
    );
  }

  void dispatchPointerData(ui.PointerData data) {
    pointerDispatcher?.call(data);
  }

  int? _backgroundTextureId;
  int? get backgroundTextureId => _backgroundTextureId;

  void setBackgroundTexture(int? textureId) {
    if (_backgroundTextureId != textureId) {
      _backgroundTextureId = textureId;
      _needsComposite = true;
    }
  }

  bool _needsComposite = false;
  Layout? _layout;
  Layout? get layout => _layout;

  void updateLayout(Layout layout, ThemeData theme) {
    if (!_needsComposite &&
        _layout != null &&
        (identical(layout, _layout) || layout == _layout)) {
      return;
    }

    _needsComposite = false;
    _layout = layout;

    final ratio = devicePixelRatio;

    // Record the HUD picture (paintNode over the whole tree, in logical coords
    // scaled by ratio into physical pixels). GPU canvas nodes carry no painter,
    // so they paint nothing; the HUD overlay paints its own content.
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.scale(ratio, ratio);
    paintNode(canvas, ui.Offset.zero, layout, theme);
    final picture = recorder.endRecording();

    // Composite the registered GPU canvas background fullscreen first, then
    // the HUD picture on top; else the fast path is the HUD picture alone.
    final sceneBuilder = ui.SceneBuilder();
    if (_backgroundTextureId != null) {
      sceneBuilder.addTexture(
        _backgroundTextureId!,
        offset: ui.Offset.zero,
        width: physicalSize.width,
        height: physicalSize.height,
      );
    }
    sceneBuilder.addPicture(ui.Offset.zero, picture);
    final scene = sceneBuilder.build();
    renderScene(scene);

    // Notify layout listeners that a new layout has been updated and drawn.
    for (final listener in List.from(_layoutListeners)) {
      listener();
    }
  }

  /// Notifies all registered view listeners (primarily the LayoutSystem).
  void notifyListeners() {
    for (final listener in List.from(_listeners)) {
      listener();
    }
  }

  /// Sets a flag indicating that a new out-of-band texture frame has been
  /// presented, which bypasses the layout-equality check on the next pass.
  void composite() {
    _needsComposite = true;
    notifyListeners();
  }

  /// Renders a composited [ui.Scene] into the bound [ui.FlutterView].
  ///
  /// Overridden by test doubles (e.g. [TestView], mock views) to intercept the
  /// composited scene instead of submitting it to a real engine surface.
  void renderScene(ui.Scene scene) {
    _flutterView?.render(scene);
  }

  static void paintNode(
    ui.Canvas canvas,
    ui.Offset accumulatedOffset,
    Layout layout,
    ThemeData theme,
  ) {
    final currentOffset = accumulatedOffset + layout.offset;

    final opacity = layout.opacity;
    if (opacity != null && opacity <= 0.0) return;

    final hasTransform = layout.transform != null;
    final useLayer = layout.isLayer;

    if (hasTransform) {
      canvas.save();
      // Apply transform around the top-left of the layout's position
      canvas.translate(currentOffset.dx, currentOffset.dy);
      canvas.transform(layout.transform!.storage);
      canvas.translate(-currentOffset.dx, -currentOffset.dy);
    }

    if (useLayer) {
      // Create a paint with the accumulated opacity, or a default paint if 1.0.
      final paint = ui.Paint();
      if (opacity != null && opacity < 1.0) {
        paint.color = ui.Color.fromRGBO(0, 0, 0, opacity);
      }
      canvas.saveLayer(currentOffset & layout.size, paint);
    }

    // 1. Draw current node
    final effectiveTheme = layout.theme ?? theme;
    layout.draw(canvas, currentOffset, layout, effectiveTheme);

    // 2. Draw children recursively
    if (layout.children != null && layout.paintChildren) {
      for (final child in layout.children!) {
        paintNode(canvas, currentOffset, child, effectiveTheme);
      }
    }

    if (useLayer) {
      canvas.restore();
    }

    if (hasTransform) {
      canvas.restore();
    }
  }
}
