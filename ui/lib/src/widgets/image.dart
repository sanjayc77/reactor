import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';

/// A hook that subscribes to an image from the [ImageCache].
///
/// Returns the [ui.Image] if loaded, or null if still loading/error.
ui.Image? useImage(String source, [String? debugLabel]) {
  final asset = useAsset<ui.Image>(source, debugLabel ?? 'useImage');
  return switch (asset) {
    AsyncData(:final data) => data,
    _ => null,
  };
}

class Image extends StatelessWidget {
  final String source;
  final double? width;
  final double? height;
  final BoxFit fit;

  const Image({
    super.key,
    required this.source,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
  });

  @override
  get props => (source, width, height, fit);

  @override
  Map<String, dynamic> toDebugJSON() => {
        ...super.toDebugJSON(),
        'source': source,
        'width': width,
        'height': height,
        'fit': fit.toString(),
      };

  @override
  Component? build() {
    final image = useImage(source);
    final constraints = useContext(constraintsContext);

    return Render(
      constraints: constraints.loosen(),
      measure: (children) {
        // If we have explicit width/height, use them.
        // Otherwise, if we have the image, use its intrinsic size.
        // Otherwise, fallback to zero.
        double? w = width;
        double? h = height;

        if (w == null && h == null && image != null) {
          w = image.width.toDouble();
          h = image.height.toDouble();
        }

        final size = constraints.constrain(ui.Size(w ?? 0, h ?? 0));

        return Layout(
          size: size,
          painter: ImagePainter(image),
        );
      },
    );
  }
}

class ImagePainter extends Painter {
  final ui.Image? image;

  const ImagePainter(this.image);

  @override
  void draw(
      ui.Canvas canvas, ui.Offset offset, Layout layout, ThemeData theme) {
    if (image == null) return;

    final src = ui.Rect.fromLTWH(
      0,
      0,
      image!.width.toDouble(),
      image!.height.toDouble(),
    );

    final dst = offset & layout.size;

    canvas.drawImageRect(
      image!,
      src,
      dst,
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is ImagePainter && image == other.image);

  @override
  int get hashCode => image.hashCode;
}
