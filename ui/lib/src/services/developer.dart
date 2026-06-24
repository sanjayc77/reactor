import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';

/// Captures the visual output of any [Fiber] in the tree as a [ui.Image].
///
/// Looks up descendants for the nearest [Render] layout component,
/// extracts the [ThemeData] from context, paints the layout offscreen, and
/// returns a [ui.Image] snapshot.
ui.Image? captureComponentAsImage(Fiber fiber) {
  // 1. Find nearest descendant Render fiber
  Fiber? renderFiber;
  walkFiber(fiber, (f) {
    if (f.component is Render) {
      renderFiber = f;
      return false; // Stop traversal
    }
    return true;
  });

  if (renderFiber == null) return null;

  // 2. Retrieve Layout from yeet state
  var layout = renderFiber!.yeets?.value as Layout?;
  if (layout == null) {
    final reduced = renderFiber!.yeets?.reduced;
    if (reduced is Layout) {
      layout = reduced;
    } else if (reduced is List && reduced.isNotEmpty) {
      final first = reduced.first;
      if (first is Layout) {
        layout = first;
      }
    }
  }
  if (layout == null) {
    final gathered = renderFiber!.gather(self: true);
    if (gathered is Layout) {
      layout = gathered;
    } else if (gathered is List && gathered.isNotEmpty) {
      final first = gathered.first;
      if (first is Layout) {
        layout = first;
      }
    }
  }
  if (layout == null) return null;

  final theme =
      renderFiber!.context.values[themeContext]?.value as ThemeData? ??
      themeContext.defaultValue ??
      ThemeData.dark();

  // 4. Paint to offscreen recorder
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final paintCtx = CanvasPaintContext(canvas, theme);
  View.paintNode(paintCtx, ui.Offset.zero, layout);
  final picture = recorder.endRecording();

  // 5. Convert to ui.Image
  final image = picture.toImageSync(
    layout.size.width.ceil(),
    layout.size.height.ceil(),
  );
  picture.dispose();

  return image;
}
