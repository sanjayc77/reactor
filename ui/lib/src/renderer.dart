import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';

class Renderer {
  final ui.FlutterView view;
  final ui.VoidCallback? _onNeedUpdate;
  final ui.VoidCallback? _onDispose;

  late final Reconciler _reconciler;
  Reconciler get reconciler => _reconciler;

  Renderer(
    Component app, {
    ui.FlutterView? view,
    ui.VoidCallback? onNeedUpdate,
    ui.VoidCallback? onDispose,
  })  : view = view ?? ui.PlatformDispatcher.instance.implicitView!,
        _onNeedUpdate = onNeedUpdate,
        _onDispose = onDispose {
    _reconciler = Reconciler(
      Builder(
        builder: () => Gather<Layout>(
          children: [
            ContextProvider<BoxConstraints>(
              context: constraintsContext,
              value: _currentConstraints,
              child: app,
            ),
          ],
          then: (results) => _paint(results, Theme.of()),
        ),
      ),
      (reconciler) => _onNeedUpdate?.call(),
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

  BoxConstraints get _currentConstraints {
    final logicalSize = view.physicalSize / view.devicePixelRatio;
    return BoxConstraints.tight(logicalSize);
  }

  Iterable<Component>? _paint(List<Layout> results, ThemeData theme) {
    assert(
      results.length == 1,
      'Renderer expected 1 result, got ${results.length}',
    );
    // Ensure we have a view to render into. On some platforms (like macOS),
    // views might be empty during the very first reconciliation pass.
    if (results.isNotEmpty) {
      final layout = results.first;
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);

      // Scale logical pixels to physical pixels
      final ratio = view.devicePixelRatio;

      canvas.scale(ratio, ratio);

      /// Recursively paint the layout tree.
      paintNode(canvas, ui.Offset.zero, layout, theme);

      final picture = recorder.endRecording();
      final sceneBuilder = ui.SceneBuilder()
        ..addPicture(ui.Offset.zero, picture);

      final scene = sceneBuilder.build();

      view.render(scene);
    }
    return null;
  }

  static void paintNode(ui.Canvas canvas, ui.Offset accumulatedOffset,
      Layout layout, ThemeData theme) {
    final currentOffset = accumulatedOffset + layout.offset;

    final opacity = layout.opacity;
    if (opacity != null && opacity <= 0.0) return;

    final hasTransform = layout.transform != null;
    // Honor the developer's request for an explicit compositor layer.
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
    // Use the theme captured by the layout node (from its original component's
    // context), or fall back to the theme propagated from the parent.
    final effectiveTheme = layout.theme ?? theme;
    layout.draw?.call(canvas, currentOffset, layout, effectiveTheme);

    // 2. Draw children recursively
    if (layout.children != null) {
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
