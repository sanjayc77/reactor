import 'dart:ui' as ui;
import 'package:meta/meta.dart';
import 'package:reactor_ui/reactor_ui.dart';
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

  /// The callback that dispatches pointer data to the [EventSystem].
  void Function(ui.PointerData)? pointerDispatcher;

  /// Callback that routes platform key events to the focus system.
  /// Returns true if the event was handled.
  bool Function(ui.KeyData)? keyEventDispatcher;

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

  @visibleForTesting
  set physicalSize(ui.Size size) {
    _physicalSize = size;
    notifyListeners();
  }

  double get devicePixelRatio =>
      _flutterView?.devicePixelRatio ?? _devicePixelRatio;

  ui.ViewPadding get padding => _flutterView?.padding ?? ui.ViewPadding.zero;

  ui.ViewPadding get viewInsets =>
      _flutterView?.viewInsets ?? ui.ViewPadding.zero;

  BoxConstraints get constraints =>
      BoxConstraints.tight(physicalSize / devicePixelRatio);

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

      notifyListeners();
    }
  }

  /// Notifies all registered view listeners (primarily the LayoutSystem).
  void notifyListeners() {
    for (final listener in List.from(_listeners)) {
      listener();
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
  }

  Component createRoot(Component app, Host host) {
    return HostSystem(
      host: host,
      child: ContextProvider<View?>(
        context: viewContext,
        value: this,
        child: AnimationSystem(
          host: host,
          child: FocusSystem(
            child: EventSystem(
              view: this,
              child: LayoutSystem(
                view: this,
                child: MediaQuery(child: OverlaySystem(child: app)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void dispatchPointerData(ui.PointerData data) {
    pointerDispatcher?.call(data);
  }

  /// Dispatches a platform key event to the registered handler.
  bool dispatchKeyData(ui.KeyData data) {
    return keyEventDispatcher?.call(data) ?? false;
  }

  Layout? _layout;
  Layout? get layout => _layout;

  void updateLayout(Layout layout, ThemeData theme) {
    if (_layout != null && (identical(layout, _layout) || layout == _layout)) {
      return;
    }

    _layout = layout;

    final ratio = devicePixelRatio;

    final sceneBuilder = ui.SceneBuilder();
    // Scale everything by devicePixelRatio at the root of the SceneBuilder
    sceneBuilder.pushTransform(
      Matrix4.diagonal3Values(ratio, ratio, 1.0).storage,
    );

    final paintCtx = ScenePaintContext(sceneBuilder, theme);
    paintNode(paintCtx, ui.Offset.zero, layout);
    paintCtx.close();

    sceneBuilder.pop();
    final scene = sceneBuilder.build();
    renderScene(scene);
  }

  /// Renders a composited [ui.Scene] into the bound [ui.FlutterView].
  ///
  /// Overridden by test doubles (e.g. [TestView], mock views) to intercept the
  /// composited scene instead of submitting it to a real engine surface.
  void renderScene(ui.Scene scene) {
    _flutterView?.render(scene);
  }

  static void paintNode(
    PaintContext ctx,
    ui.Offset accumulatedOffset,
    Layout layout,
  ) {
    final currentOffset = accumulatedOffset + layout.offset;

    final opacity = layout.opacity;
    if (opacity != null && opacity <= 0.0) return;

    final hasTransform = layout.transform != null;
    final useLayer = layout.isLayer && opacity != null && opacity < 1.0;

    if (hasTransform) {
      final translation = Matrix4.translationValues(
        currentOffset.dx,
        currentOffset.dy,
        0.0,
      );
      final inverseTranslation = Matrix4.translationValues(
        -currentOffset.dx,
        -currentOffset.dy,
        0.0,
      );
      final combined = translation * layout.transform! * inverseTranslation;
      ctx.pushTransform(combined);
    }

    if (useLayer) {
      ctx.pushOpacity(opacity, bounds: currentOffset & layout.size);
    }

    // 1. Draw current node
    final previousTheme = ctx.theme;
    if (layout.theme != null) {
      ctx.theme = layout.theme!;
    }

    layout.draw(ctx, currentOffset, layout);

    // 2. Draw children recursively
    if (layout.children != null && layout.paintChildren) {
      for (final child in layout.children!) {
        paintNode(ctx, currentOffset, child);
      }
    }

    ctx.theme = previousTheme;

    if (useLayer) {
      ctx.pop();
    }

    if (hasTransform) {
      ctx.pop();
    }
  }
}
