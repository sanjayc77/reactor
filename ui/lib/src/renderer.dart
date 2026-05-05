import 'dart:ui' as ui;
import 'package:reactor_core/reactor_core.dart';
import 'builtins.dart';

Reconciler render(Component app) {
  return Renderer(app).reconciler;
}

class Renderer {
  late final Reconciler _reconciler;
  Reconciler get reconciler => _reconciler;

  Renderer(Component app) {
    _reconciler = reconcile(
      Gather<Layout>(
        children: app,
        then: _paint,
      ),
      (reconciler) => ui.PlatformDispatcher.instance.scheduleFrame(),
    );

    ui.PlatformDispatcher.instance.onBeginFrame =
        (duration) => _reconciler.reconcile();
  }

  Iterable<Component>? _paint(List<Layout> results) {
    assert(
      results.length == 1,
      'Renderer expected 1 result, got ${results.length}',
    );
    if (results.isNotEmpty) {
      final layout = results.first;
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);

      /// Recursively paint the layout tree.
      _paintNode(canvas, ui.Offset.zero, layout);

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

  void _paintNode(
      ui.Canvas canvas, ui.Offset accumulatedOffset, Layout layout) {
    final currentOffset = accumulatedOffset + layout.offset;

    final hasTransform = layout.transform != null;
    final hasOpacity = layout.opacity != null && layout.opacity! < 1.0;

    if (hasTransform) {
      canvas.save();
      // Apply transform around the top-left of the layout's position
      canvas.translate(currentOffset.dx, currentOffset.dy);
      canvas.transform(layout.transform!.storage);
      canvas.translate(-currentOffset.dx, -currentOffset.dy);
    }

    if (hasOpacity) {
      final paint = ui.Paint()
        ..color = ui.Color.fromRGBO(0, 0, 0, layout.opacity!);
      canvas.saveLayer(currentOffset & layout.size, paint);
    }

    // 1. Draw current node
    layout.draw?.call(canvas, currentOffset, layout);

    // 2. Draw children recursively
    if (layout.children != null) {
      for (final child in layout.children!) {
        _paintNode(canvas, currentOffset, child);
      }
    }

    if (hasOpacity) {
      canvas.restore();
    }

    if (hasTransform) {
      canvas.restore();
    }
  }
}
