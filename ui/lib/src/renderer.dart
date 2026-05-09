import 'dart:ui' as ui;
import 'package:meta/meta.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'system/layout_system.dart';
import 'system/image_cache_system.dart';
import 'dispatcher.dart';

class Renderer {
  final ui.FlutterView view;
  final ui.VoidCallback? _onNeedUpdate;
  final ui.VoidCallback? _onDispose;

  late final Reconciler _reconciler;
  Reconciler get reconciler => _reconciler;

  final ViewMetrics metrics;

  @internal
  Renderer(
    Component app, {
    ui.FlutterView? view,
    ui.VoidCallback? onNeedUpdate,
    ui.VoidCallback? onDispose,
  })  : view = view ?? ui.PlatformDispatcher.instance.implicitView!,
        _onNeedUpdate = onNeedUpdate,
        _onDispose = onDispose,
        metrics = ViewMetrics(
          physicalSize: (view ?? ui.PlatformDispatcher.instance.implicitView!)
              .physicalSize,
          devicePixelRatio:
              (view ?? ui.PlatformDispatcher.instance.implicitView!)
                  .devicePixelRatio,
        ) {
    _reconciler = Reconciler(
      ImageCacheSystem(
        child: LayoutSystem(
          view: this.view,
          metrics: metrics,
          child: app,
        ),
      ),
      (_) => _onNeedUpdate?.call(),
    );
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
