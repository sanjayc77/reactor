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
      painter: ImagePainter(image),
      delegate: ImageLayoutDelegate(image: image, width: width, height: height),
    );
  }
}

class ImageLayoutDelegate extends LayoutDelegate {
  final ui.Image? image;
  final double? width;
  final double? height;

  const ImageLayoutDelegate({required this.image, this.width, this.height});

  @override
  get props => (image, width, height);

  @override
  Layout performLayout(BoxConstraints constraints, List<Layout> children) {
    double? w = width;
    double? h = height;

    if (w == null && h == null && image != null) {
      w = image!.width.toDouble();
      h = image!.height.toDouble();
    }

    final size = constraints.constrain(ui.Size(w ?? 0, h ?? 0));
    return Layout(size: size);
  }
}

class ImagePainter extends Painter {
  final ui.Image? image;

  const ImagePainter(this.image);

  @override
  get props => (image,);

  @override
  void draw(PaintContext ctx, ui.Offset offset, Layout layout) {
    if (image == null) return;

    final src = ui.Rect.fromLTWH(
      0,
      0,
      image!.width.toDouble(),
      image!.height.toDouble(),
    );

    final dst = offset & layout.size;

    ctx.canvas.drawImageRect(
      image!,
      src,
      dst,
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
  }
}
