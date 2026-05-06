import 'dart:ui' as ui;
import 'package:reactor_core/reactor_core.dart';
import 'builtins.dart';
import 'widgets/widget.dart';
import 'package:meta/meta.dart';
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
      Gather<Layout>(
        children: [
          ContextProvider<BoxConstraints>(
            context: constraintsContext,
            value: _currentConstraints,
            child: app,
          ),
        ],
        then: _paint,
      ),
      (reconciler) => ui.PlatformDispatcher.instance.scheduleFrame(),
    );

    ui.PlatformDispatcher.instance.onBeginFrame =
        (duration) => _reconciler.reconcile();

    ui.PlatformDispatcher.instance.onMetricsChanged = () {
      _reconciler.update(Gather<Layout>(
        children: [
          ContextProvider<BoxConstraints>(
            context: constraintsContext,
            value: _currentConstraints,
            child: app,
          ),
        ],
        then: _paint,
      ));
    };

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

  Iterable<Component>? _paint(List<Layout> results) {
    assert(
      results.length == 1,
      'Renderer expected 1 result, got ${results.length}',
    );
    if (results.isNotEmpty) {
      final layout = results.first;
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);

      // Scale logical pixels to physical pixels
      final view = ui.PlatformDispatcher.instance.views.first;
      final ratio = view.devicePixelRatio;

      canvas.scale(ratio, ratio);

      /// Recursively paint the layout tree.
      paintNode(canvas, ui.Offset.zero, layout);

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

  static void paintNode(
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
        paintNode(canvas, currentOffset, child);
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
