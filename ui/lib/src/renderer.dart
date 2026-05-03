import 'dart:ui';
import 'package:reactor_core/reactor_core.dart';
import 'rendering.dart';

void render(Component app) {
  Renderer(app);
}

class Renderer {
  late final Reconciler _reconciler;

  Renderer(Component app) {
    _reconciler = reconcile(
      Gather<Layout>(
        children: app,
        then: _paint,
      ),
      (reconciler) => PlatformDispatcher.instance.scheduleFrame(),
    );

    PlatformDispatcher.instance.onBeginFrame =
        (duration) => _reconciler.reconcile();
  }

  Iterable<Component>? _paint(List<Layout> results) {
    assert(
      results.length == 1,
      'Renderer expected 1 result, got ${results.length}',
    );
    if (results.isNotEmpty) {
      final layout = results.first;
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);

      /// Recursively paint the layout tree.
      _paintNode(canvas, Offset.zero, layout);

      final picture = recorder.endRecording();
      final sceneBuilder = SceneBuilder()..addPicture(Offset.zero, picture);

      final scene = sceneBuilder.build();

      // Submit to the first available view
      if (PlatformDispatcher.instance.views.isNotEmpty) {
        PlatformDispatcher.instance.views.first.render(scene);
      }
    }
    return null;
  }

  void _paintNode(Canvas canvas, Offset accumulatedOffset, Layout layout) {
    final currentOffset = accumulatedOffset + layout.offset;

    // 1. Draw current node
    layout.drawable?.draw(canvas, currentOffset, layout);

    // 2. Draw children recursively
    if (layout.children != null) {
      for (final child in layout.children!) {
        _paintNode(canvas, currentOffset, child);
      }
    }
  }
}
