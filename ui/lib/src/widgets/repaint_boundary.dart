import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';

/// A component that caches the pre-recorded drawing operations of its child
/// subtree into a stable [ui.Picture].
///
/// Unlike standard widgets that recurse on every paint frame, [RepaintBoundary]
/// bypasses the paint walk for the child subtree if it is structurally and
/// values-wise unchanged, drawing the cached picture instead.
///
/// It preserves the child subtree in the [Layout] tree, allowing hit-testing
/// and layout coordinate tracking to work seamlessly.
class RepaintBoundary extends StatelessWidget {
  final Component child;

  const RepaintBoundary({super.key, required this.child});

  @override
  get props => (child,);

  @override
  Component? build() {
    // 1. Stable references to hold cached picture and layout
    final pictureRef = useRef<ui.Picture?>(null);
    final lastLayoutRef = useRef<Layout?>(null);

    // 2. Resource hook to guarantee native picture cleanup on unmount/recreate
    useResource((onDispose) {
      onDispose(() {
        pictureRef.value?.dispose();
        pictureRef.value = null;
        lastLayoutRef.value = null;
      });
    }, []);

    // 3. Obtain the current theme Context
    final theme = useContext(themeContext);

    return Render(
      child: child,
      delegate: RepaintBoundaryLayoutDelegate(
        pictureRef: pictureRef,
        lastLayoutRef: lastLayoutRef,
        theme: theme,
      ),
    );
  }
}

class RepaintBoundaryLayoutDelegate extends LayoutDelegate {
  final Ref<ui.Picture?> pictureRef;
  final Ref<Layout?> lastLayoutRef;
  final ThemeData theme;

  const RepaintBoundaryLayoutDelegate({
    required this.pictureRef,
    required this.lastLayoutRef,
    required this.theme,
  });

  @override
  get props => (pictureRef, lastLayoutRef, theme);

  @override
  Layout performLayout(BoxConstraints constraints, List<Layout> children) {
    if (children.isEmpty) return const Layout(size: ui.Size.zero);

    final childLayout = children.first;

    // If the child's Layout is value-equal to the last one we measured,
    // and we have a cached picture, reuse it.
    if (pictureRef.value != null &&
        lastLayoutRef.value != null &&
        (identical(childLayout, lastLayoutRef.value) ||
            childLayout == lastLayoutRef.value)) {
      return Layout(
        size: childLayout.size,
        painter: RepaintBoundaryPainter(pictureRef.value),
        // Preserves children for hit-testing & tracking!
        children: [childLayout],
        // Bypasses paint tree recursion!
        paintChildren: false,
      );
    }

    // Otherwise, child layout has changed or this is the first frame.
    // We must re-record the child layout.

    // Cleanup the previous picture to prevent native VRAM memory leaks
    pictureRef.value?.dispose();

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final paintCtx = CanvasPaintContext(canvas, theme);

    // Record the child's drawing commands
    View.paintNode(paintCtx, ui.Offset.zero, childLayout);

    final newPicture = recorder.endRecording();

    // Update references
    pictureRef.value = newPicture;
    lastLayoutRef.value = childLayout;

    return Layout(
      size: childLayout.size,
      painter: RepaintBoundaryPainter(newPicture),
      // Preserves children for hit-testing & tracking!
      children: [childLayout],
      // Bypasses paint tree recursion!
      paintChildren: false,
    );
  }
}

class RepaintBoundaryPainter extends Painter {
  final ui.Picture? picture;

  const RepaintBoundaryPainter(this.picture);

  @override
  get props => (picture,);

  @override
  void draw(PaintContext ctx, ui.Offset offset, Layout layout) {
    if (picture != null) {
      final canvas = ctx.canvas;
      canvas.save();
      canvas.translate(offset.dx, offset.dy);
      canvas.drawPicture(picture!);
      canvas.restore();
    }
  }
}
