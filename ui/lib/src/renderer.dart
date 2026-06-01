import 'dart:ui' as ui;
import 'package:meta/meta.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'services/view.dart';
import 'services/host.dart';
import 'services/developer.dart';

/// Renders a [Component] tree into the specified [view].
///
/// If no [view] is provided, the implicit primary view is used.
/// The [debug] flag determines whether debug/inspector functionality (like VM
/// service RPC extensions and tree tracking) is enabled.
///
/// NOTE: Debug features are only compiled and executed in non-release builds
/// (debug and profile modes). In release builds, this flag is ignored and has
/// no effect.
Renderer render(Component app, [ui.FlutterView? view, bool debug = true]) {
  final host = PlatformHost.instance;
  final targetView =
      view != null ? host.wrapFlutterView(view) : host.implicitView;
  if (targetView == null) {
    throw StateError('No view available to render into.');
  }

  targetView.mount(app, debug: debug, host: host);
  return targetView.renderer;
}

class Renderer {
  final View view;
  final Component app;
  final Host host;
  final ui.VoidCallback? _onNeedUpdate;
  final ui.VoidCallback? _onDispose;

  late final Reconciler _reconciler;
  Reconciler get reconciler => _reconciler;

  @internal
  Renderer(
    this.app, {
    required this.view,
    required this.host,
    ui.VoidCallback? onNeedUpdate,
    ui.VoidCallback? onDispose,
    bool debug = true,
  })  : _onNeedUpdate = onNeedUpdate,
        _onDispose = onDispose {
    // Setup the render pipeline:
    // 1. HostSystem provides host interface (MockHost or PlatformHost).
    // 2. LayoutSystem provides constraint reductions and painting context.
    _reconciler = Reconciler(
      view.createRoot(app, host),
      (_) => _onNeedUpdate?.call(),
      debug: debug,
      debugName: 'View ${view.viewId}',
    );

    // Register service extensions in debug builds using assert
    assert(() {
      if (debug) {
        registerReactorServiceExtensions(_reconciler);
      }
      return true;
    }());
  }

  /// Reassembles the application, forcing a full re-render.
  void reassemble() {
    _reconciler.reassemble();
  }

  /// Reconciles the fiber tree.
  void reconcile() {
    _reconciler.reconcile();
  }

  /// Disposes of the renderer and its associated reconciler.
  void dispose() {
    _reconciler.dispose();
    _onDispose?.call();
  }
}
