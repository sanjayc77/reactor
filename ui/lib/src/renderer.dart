import 'dart:ui' as ui;
import 'package:meta/meta.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'binding/binding.dart' as binding;

void render(Component app) {
  if (binding.kDebugMode) {
    binding.ensureInitialized();
  }
  Renderer(app);
}

@internal
class Renderer {
  late final Reconciler _reconciler;
  Reconciler get reconciler => _reconciler;

  Renderer(Component app) {
    _reconciler = reconcile(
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
      (reconciler) => ui.PlatformDispatcher.instance.scheduleFrame(),
    );

    ui.PlatformDispatcher.instance.onBeginFrame =
        (duration) => _reconciler.reconcile();

    ui.PlatformDispatcher.instance.onMetricsChanged = reassemble;

    if (binding.kDebugMode) {
      binding.addReassembleListener(reassemble);
    }
  }

  /// Reassembles the application, forcing a full re-render.
  void reassemble() {
    _reconciler.reassemble();
  }

  BoxConstraints get _currentConstraints {
    final view = ui.PlatformDispatcher.instance.views.isNotEmpty
        ? ui.PlatformDispatcher.instance.views.first
        : null;
    if (view == null) return const BoxConstraints();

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
    if (results.isNotEmpty && ui.PlatformDispatcher.instance.views.isNotEmpty) {
      final layout = results.first;
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);

      // Scale logical pixels to physical pixels
      final view = ui.PlatformDispatcher.instance.views.first;
      final ratio = view.devicePixelRatio;

      canvas.scale(ratio, ratio);

      /// Recursively paint the layout tree.
      paintNode(canvas, ui.Offset.zero, layout, theme);

      final picture = recorder.endRecording();
      final sceneBuilder = ui.SceneBuilder()
        ..addPicture(ui.Offset.zero, picture);

      final scene = sceneBuilder.build();

      // Submit to the first available view
      if (ui.PlatformDispatcher.instance.views.isNotEmpty) {
        ui.PlatformDispatcher.instance.views.first.render(scene);
      }
    }
    return null;
  }

  static void paintNode(ui.Canvas canvas, ui.Offset accumulatedOffset,
      Layout layout, ThemeData theme) {
    final currentOffset = accumulatedOffset + layout.offset;

    final opacity = layout.opacity;
    if (opacity != null && opacity <= 0.0) return;
    
    final hasTransform = layout.transform != null;
    // Only use saveLayer if explicitly requested by a Composition Layer.
    // Otherwise, we assume leaf nodes handle their own opacity via the Paint
    // objects.
    final useLayer = layout.isLayer && opacity != null && opacity < 1.0;

    if (hasTransform) {
      canvas.save();
      // Apply transform around the top-left of the layout's position
      canvas.translate(currentOffset.dx, currentOffset.dy);
      canvas.transform(layout.transform!.storage);
      canvas.translate(-currentOffset.dx, -currentOffset.dy);
    }

    if (useLayer) {
      final paint = ui.Paint()
        ..color = ui.Color.fromRGBO(0, 0, 0, layout.opacity!);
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
