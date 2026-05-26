import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import '../system/layout_system.dart';

/// A component that caches the pre-recorded drawing operations of its child
/// subtree into a stable [ui.Picture].
///
/// When the child's layout tree is structurally and values-wise unchanged,
/// `Bake` returns a leaf [Layout] with `children: null` and draws the cached
/// picture directly. This completely bypasses the CPU paint walk recursion for
/// the child subtree, allowing the underlying graphics engine (Skia/Impeller)
/// to hardware-accelerate transformations.
class Bake extends StatelessWidget {
  final Component child;

  const Bake({
    super.key,
    required this.child,
  });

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
      measure: (results) {
        if (results.isEmpty) return const Layout(size: ui.Size.zero);

        final childLayout = results.first;

        // If the child's Layout is value-equal to the last one we measured,
        // and we have a cached picture, reuse it.
        if (pictureRef.value != null &&
            lastLayoutRef.value != null &&
            (identical(childLayout, lastLayoutRef.value) ||
                childLayout == lastLayoutRef.value)) {
          return Layout(
            size: childLayout.size,
            painter: BakePainter(pictureRef.value),
            children: null, // Bypasses paint tree recursion!
          );
        }

        // Otherwise, child layout has changed or this is the first frame.
        // We must re-record the child layout.

        // Cleanup the previous picture to prevent native VRAM memory leaks
        pictureRef.value?.dispose();

        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);

        // Record the child's drawing commands
        LayoutSystem.paintNode(canvas, ui.Offset.zero, childLayout, theme);

        final newPicture = recorder.endRecording();

        // Update references
        pictureRef.value = newPicture;
        lastLayoutRef.value = childLayout;

        return Layout(
          size: childLayout.size,
          painter: BakePainter(newPicture),
          children: null, // Bypasses paint tree recursion!
        );
      },
    );
  }
}

class BakePainter extends Painter {
  final ui.Picture? picture;

  const BakePainter(this.picture);

  @override
  void draw(
      ui.Canvas canvas, ui.Offset offset, Layout layout, ThemeData theme) {
    if (picture != null) {
      canvas.save();
      canvas.translate(offset.dx, offset.dy);
      canvas.drawPicture(picture!);
      canvas.restore();
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BakePainter && picture == other.picture);

  @override
  int get hashCode => picture.hashCode;
}
