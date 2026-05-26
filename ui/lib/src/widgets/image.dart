import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';

/// A hook that subscribes to an image from the [ImageCache].
///
/// Returns the [ui.Image] if loaded, or null if still loading/error.
ui.Image? useImage(String source, [String? debugLabel]) {
  final (image, _, _) = useAsset<ui.Image>(source, debugLabel ?? 'useImage');
  return image;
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

        return ImageLayout(
          size: size,
          image: image,
        );
      },
    );
  }
}

class ImageLayout extends Layout {
  final ui.Image? image;

  const ImageLayout({
    required super.size,
    required this.image,
    super.offset,
    super.children,
    super.data,
    super.transform,
    super.opacity,
    super.isLayer = false,
    super.theme,
  });

  @override
  DrawCallback? get draw => _draw;

  void _draw(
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
  ImageLayout copyWith({
    ui.Size? size,
    ui.Offset? offset,
    List<Layout>? children,
    LayoutData? data,
    DrawCallback? draw,
    Matrix4? transform,
    double? opacity,
    bool? isLayer,
    ThemeData? theme,
  }) {
    return ImageLayout(
      size: size ?? this.size,
      offset: offset ?? this.offset,
      image: image,
      children: children ?? this.children,
      data: data ?? this.data,
      transform: transform ?? this.transform,
      opacity: opacity ?? this.opacity,
      isLayer: isLayer ?? this.isLayer,
      theme: theme ?? this.theme,
    );
  }

  @override
  bool operator ==(Object other) =>
      super == other && other is ImageLayout && image == other.image;

  @override
  int get hashCode => Object.hash(super.hashCode, image);
}
