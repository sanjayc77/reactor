import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import 'package:vector_graphics_codec/vector_graphics_codec.dart';
import 'package:vector_graphics_compiler/vector_graphics_compiler.dart';
import 'listener.dart';
import 'utils.dart';

class _PictureInfo {
  final ui.Picture picture;
  final ui.Size size;
  const _PictureInfo({required this.picture, required this.size});
}

/// A component that directly renders a pre-compiled bytecode vector graphic payload.
class VectorGraphic extends Component {
  final Uint8List bytes;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;
  final ui.Color? color;
  final ui.BlendMode colorBlendMode;

  const VectorGraphic({
    super.key,
    required this.bytes,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
    this.color,
    this.colorBlendMode = ui.BlendMode.srcIn,
  });

  @override
  get props => (bytes, width, height, fit, alignment, color, colorBlendMode);

  @override
  Iterable<Component>? render() {
    final pictureInfo = useMemo(() {
      if (bytes.isEmpty) return null;

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      final listener = ReactorVectorGraphicsListener(canvas: canvas);
      VectorGraphicsCodec().decode(ByteData.sublistView(bytes), listener);
      final picture = recorder.endRecording();
      return _PictureInfo(picture: picture, size: listener.size);
    }, [bytes]);

    final path = useMemo(() {
      if (bytes.isEmpty) return null;
      return extractVectorPath(bytes);
    }, [bytes]);

    if (pictureInfo == null) {
      return SizedBox(width: width ?? 0, height: height ?? 0);
    }

    return Render(
      constraints: BoxConstraints(
        minWidth: width ?? 0,
        maxWidth: width ?? double.infinity,
        minHeight: height ?? 0,
        maxHeight: height ?? double.infinity,
      ),
      painter: VectorGraphicPainter(
        info: pictureInfo,
        fit: fit,
        alignment: alignment,
        color: color,
        blendMode: colorBlendMode,
      ),
      delegate: VectorGraphicLayoutDelegate(
        width: width,
        height: height,
        pictureInfo: pictureInfo,
        path: path,
        fit: fit,
        alignment: alignment,
      ),
    );
  }
}

class VectorGraphicLayoutDelegate extends LayoutDelegate {
  final double? width;
  final double? height;
  final _PictureInfo pictureInfo;
  final ui.Path? path;
  final BoxFit fit;
  final Alignment alignment;

  const VectorGraphicLayoutDelegate({
    this.width,
    this.height,
    required this.pictureInfo,
    this.path,
    required this.fit,
    required this.alignment,
  });

  @override
  get props => (width, height, pictureInfo, path, fit, alignment);

  @override
  Layout performLayout(BoxConstraints constraints, List<Layout> children) {
    final double w = width ?? pictureInfo.size.width;
    final double h = height ?? pictureInfo.size.height;

    ui.Path? transformedPath;
    if (path != null) {
      final double srcW = pictureInfo.size.width;
      final double srcH = pictureInfo.size.height;
      if (srcW > 0 && srcH > 0 && w > 0 && h > 0) {
        double scaleX = w / srcW;
        double scaleY = h / srcH;

        switch (fit) {
          case BoxFit.fill:
            break;
          case BoxFit.contain:
            final double scale = scaleX < scaleY ? scaleX : scaleY;
            scaleX = scale;
            scaleY = scale;
            break;
          case BoxFit.cover:
            final double scale = scaleX > scaleY ? scaleX : scaleY;
            scaleX = scale;
            scaleY = scale;
            break;
          case BoxFit.fitWidth:
            scaleY = scaleX;
            break;
          case BoxFit.fitHeight:
            scaleX = scaleY;
            break;
          case BoxFit.none:
            scaleX = 1.0;
            scaleY = 1.0;
            break;
          case BoxFit.scaleDown:
            final double scale = scaleX < scaleY ? scaleX : scaleY;
            final double finalScale = scale < 1.0 ? scale : 1.0;
            scaleX = finalScale;
            scaleY = finalScale;
            break;
        }

        final double finalW = srcW * scaleX;
        final double finalH = srcH * scaleY;
        final double dx = (w - finalW) * (alignment.x + 1.0) / 2.0;
        final double dy = (h - finalH) * (alignment.y + 1.0) / 2.0;

        final matrix = Matrix4.translationValues(dx, dy, 0.0)
          ..multiply(Matrix4.diagonal3Values(scaleX, scaleY, 1.0));
        transformedPath = path!.transform(matrix.storage);
      }
    }

    return Layout(
      size: ui.Size(w, h),
      shape: transformedPath,
    );
  }
}

/// A convenience component that dynamically loads SVGs or vector graphics from
/// a string, asset path, or URL, compiles them, and renders them.
class SvgPicture extends Component {
  final String source;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;
  final ui.Color? color;
  final ui.BlendMode colorBlendMode;

  const SvgPicture(
    this.source, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
    this.color,
    this.colorBlendMode = ui.BlendMode.srcIn,
  });

  @override
  get props => (source, width, height, fit, alignment, color, colorBlendMode);

  @override
  Iterable<Component>? render() {
    final isRawSvg = source.trim().startsWith('<svg');

    if (isRawSvg) {
      final compiledBytes = useMemo(() {
        return encodeSvg(
          xml: source,
          debugName: 'SvgPicture.string',
          enableMaskingOptimizer: false,
          enableClippingOptimizer: false,
          enableOverdrawOptimizer: false,
        );
      }, [source]);

      return VectorGraphic(
        bytes: compiledBytes,
        width: width,
        height: height,
        fit: fit,
        alignment: alignment,
        color: color,
        colorBlendMode: colorBlendMode,
      );
    }

    return _SvgAssetPicture(
      source: source,
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      color: color,
      colorBlendMode: colorBlendMode,
    );
  }
}

class _SvgAssetPicture extends Component {
  final String source;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;
  final ui.Color? color;
  final ui.BlendMode colorBlendMode;

  const _SvgAssetPicture({
    required this.source,
    this.width,
    this.height,
    required this.fit,
    required this.alignment,
    this.color,
    required this.colorBlendMode,
  });

  @override
  get props => (source, width, height, fit, alignment, color, colorBlendMode);

  @override
  Iterable<Component>? render() {
    final bytesAsset = useAsset<ByteData>(source);

    if (bytesAsset case AsyncData(data: final bytesData)) {
      final rawBytes = bytesData.buffer.asUint8List();

      final isCompiled = useMemo(() {
        final isSvgExtension = source.toLowerCase().endsWith('.svg');
        final isXmlStart =
            rawBytes.isNotEmpty && rawBytes[0] == 60; // 60 is '<'

        if (isSvgExtension || isXmlStart) {
          final svgString = utf8.decode(rawBytes);
          return encodeSvg(
            xml: svgString,
            debugName: source,
            enableMaskingOptimizer: false,
            enableClippingOptimizer: false,
            enableOverdrawOptimizer: false,
          );
        }
        return rawBytes;
      }, [rawBytes, source]);

      return VectorGraphic(
        bytes: isCompiled,
        width: width,
        height: height,
        fit: fit,
        alignment: alignment,
        color: color,
        colorBlendMode: colorBlendMode,
      );
    }

    return SizedBox(width: width ?? 0, height: height ?? 0);
  }
}

void _paintGraphic(
  ui.Canvas canvas,
  ui.Offset offset,
  ui.Size layoutSize,
  _PictureInfo info,
  BoxFit fit,
  Alignment alignment,
  ui.Color? color,
  ui.BlendMode blendMode,
) {
  final double srcW = info.size.width;
  final double srcH = info.size.height;
  final double dstW = layoutSize.width;
  final double dstH = layoutSize.height;
  if (srcW <= 0 || srcH <= 0 || dstW <= 0 || dstH <= 0) return;

  // Calculate scale factors.
  double scaleX = dstW / srcW;
  double scaleY = dstH / srcH;

  switch (fit) {
    case BoxFit.fill:
      break;
    case BoxFit.contain:
      final double scale = scaleX < scaleY ? scaleX : scaleY;
      scaleX = scale;
      scaleY = scale;
      break;
    case BoxFit.cover:
      final double scale = scaleX > scaleY ? scaleX : scaleY;
      scaleX = scale;
      scaleY = scale;
      break;
    case BoxFit.fitWidth:
      scaleY = scaleX;
      break;
    case BoxFit.fitHeight:
      scaleX = scaleY;
      break;
    case BoxFit.none:
      scaleX = 1.0;
      scaleY = 1.0;
      break;
    case BoxFit.scaleDown:
      final double scale = scaleX < scaleY ? scaleX : scaleY;
      final double finalScale = scale < 1.0 ? scale : 1.0;
      scaleX = finalScale;
      scaleY = finalScale;
      break;
  }

  // Calculate alignment positioning offsets.
  final double finalW = srcW * scaleX;
  final double finalH = srcH * scaleY;

  final double dx = (dstW - finalW) * (alignment.x + 1.0) / 2.0;
  final double dy = (dstH - finalH) * (alignment.y + 1.0) / 2.0;

  canvas.save();
  canvas.translate(offset.dx + dx, offset.dy + dy);
  canvas.scale(scaleX, scaleY);

  if (color != null) {
    final filterPaint = ui.Paint()
      ..colorFilter = ui.ColorFilter.mode(color, blendMode);
    canvas.saveLayer(null, filterPaint);
    canvas.drawPicture(info.picture);
    canvas.restore();
  } else {
    canvas.drawPicture(info.picture);
  }
  canvas.restore();
}

class VectorGraphicPainter extends Painter {
  final _PictureInfo info;
  final BoxFit fit;
  final Alignment alignment;
  final ui.Color? color;
  final ui.BlendMode blendMode;

  const VectorGraphicPainter({
    required this.info,
    required this.fit,
    required this.alignment,
    required this.color,
    required this.blendMode,
  });

  @override
  get props => (info, fit, alignment, color, blendMode);

  @override
  void draw(PaintContext ctx, ui.Offset offset, Layout layout) {
    _paintGraphic(
      ctx.canvas,
      offset,
      layout.size,
      info,
      fit,
      alignment,
      color,
      blendMode,
    );
  }
}
