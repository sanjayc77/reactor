import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:vector_graphics_codec/vector_graphics_codec.dart';

/// A listener that decodes vector graphic bytecode and renders it directly to a
/// [ui.Canvas].
class ReactorVectorGraphicsListener extends VectorGraphicsCodecListener {
  final ui.Canvas? canvas;

  /// Cached sizing info.
  ui.Size size = ui.Size.zero;

  /// Maps containing decoded vector objects.
  final Map<int, ui.Path> paths = {};
  final Map<int, ui.Paint> paints = {};
  final Map<int, ui.Shader> shaders = {};
  final Map<int, _TextConfig> textConfigs = {};
  final Map<int, ui.Image> images = {};
  final Map<int, _TextPosition> textPositions = {};

  ui.Path? _currentPath;
  int? _currentPathId;

  _TextPosition? _currentTextPosition;

  ReactorVectorGraphicsListener({this.canvas});

  @override
  void onSize(double width, double height) {
    size = ui.Size(width, height);
  }

  @override
  void onLinearGradient(
    double fromX,
    double fromY,
    double toX,
    double toY,
    Int32List colors,
    Float32List? offsets,
    int tileMode,
    int id,
  ) {
    final colorList = colors.map((c) => ui.Color(c)).toList();
    final tile = ui.TileMode.values[tileMode];
    shaders[id] = ui.Gradient.linear(
      ui.Offset(fromX, fromY),
      ui.Offset(toX, toY),
      colorList,
      offsets?.isEmpty == true ? null : offsets,
      tile,
    );
  }

  @override
  void onRadialGradient(
    double centerX,
    double centerY,
    double radius,
    double? focalX,
    double? focalY,
    Int32List colors,
    Float32List? offsets,
    Float64List? transform,
    int tileMode,
    int id,
  ) {
    final colorList = colors.map((c) => ui.Color(c)).toList();
    final tile = ui.TileMode.values[tileMode];
    shaders[id] = ui.Gradient.radial(
      ui.Offset(centerX, centerY),
      radius,
      colorList,
      offsets?.isEmpty == true ? null : offsets,
      tile,
      transform,
      focalX != null && focalY != null ? ui.Offset(focalX, focalY) : null,
    );
  }

  @override
  void onPaintObject({
    required int color,
    required int? strokeCap,
    required int? strokeJoin,
    required int blendMode,
    required double? strokeMiterLimit,
    required double? strokeWidth,
    required int paintStyle,
    required int id,
    required int? shaderId,
  }) {
    final paint = ui.Paint()
      ..color = ui.Color(color)
      ..blendMode = ui.BlendMode.values[blendMode]
      ..style = ui.PaintingStyle.values[paintStyle];

    if (strokeCap != null) {
      paint.strokeCap = ui.StrokeCap.values[strokeCap];
    }
    if (strokeJoin != null) {
      paint.strokeJoin = ui.StrokeJoin.values[strokeJoin];
    }
    if (strokeMiterLimit != null) {
      paint.strokeMiterLimit = strokeMiterLimit;
    }
    if (strokeWidth != null) {
      paint.strokeWidth = strokeWidth;
    }
    if (shaderId != null && shaders.containsKey(shaderId)) {
      paint.shader = shaders[shaderId];
    }

    paints[id] = paint;
  }

  @override
  void onPathStart(int id, int fillType) {
    _currentPathId = id;
    _currentPath = ui.Path();
    _currentPath!.fillType =
        fillType == 1 ? ui.PathFillType.evenOdd : ui.PathFillType.nonZero;
  }

  @override
  void onPathMoveTo(double x, double y) {
    _currentPath?.moveTo(x, y);
  }

  @override
  void onPathLineTo(double x, double y) {
    _currentPath?.lineTo(x, y);
  }

  @override
  void onPathCubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) {
    _currentPath?.cubicTo(x1, y1, x2, y2, x3, y3);
  }

  @override
  void onPathClose() {
    _currentPath?.close();
  }

  @override
  void onPathFinished() {
    if (_currentPathId != null && _currentPath != null) {
      paths[_currentPathId!] = _currentPath!;
    }
    _currentPath = null;
    _currentPathId = null;
  }

  @override
  void onDrawPath(int pathId, int? paintId, int? patternId) {
    final path = paths[pathId];
    if (path == null) return;

    final paint = paintId != null ? paints[paintId] : ui.Paint();
    canvas?.drawPath(path, paint ?? ui.Paint());
  }

  @override
  void onDrawVertices(
    Float32List vertices,
    Uint16List? indices,
    int? paintId,
  ) {
    final paint = paintId != null ? paints[paintId] : ui.Paint();
    // Reconstruct vertices.
    final rawVertices = ui.Vertices(
      ui.VertexMode.triangles,
      vertices.buffer.asByteData().buffer.asOffsetList(vertices.length),
      indices: indices,
    );
    canvas?.drawVertices(
        rawVertices, ui.BlendMode.srcOver, paint ?? ui.Paint());
  }

  @override
  void onClipPath(int pathId) {
    final path = paths[pathId];
    if (path != null) {
      canvas?.clipPath(path);
    }
  }

  @override
  void onSaveLayer(int paintId) {
    final paint = paints[paintId];
    canvas?.saveLayer(null, paint ?? ui.Paint());
  }

  @override
  void onRestoreLayer() {
    canvas?.restore();
  }

  @override
  void onMask() {
    // Standard vector_graphics mask uses canvas layers.
    canvas?.saveLayer(null, ui.Paint()..blendMode = ui.BlendMode.dstIn);
  }

  @override
  void onTextConfig(
    String text,
    String? fontFamily,
    double xAnchorMultiplier,
    int fontWeight,
    double fontSize,
    int decoration,
    int decorationStyle,
    int decorationColor,
    int id,
  ) {
    textConfigs[id] = _TextConfig(
      text: text,
      fontFamily: fontFamily,
      xAnchorMultiplier: xAnchorMultiplier,
      fontWeight: fontWeight,
      fontSize: fontSize,
      decoration: decoration,
      decorationStyle: decorationStyle,
      decorationColor: decorationColor,
    );
  }

  @override
  void onDrawText(int textId, int? fillId, int? strokeId, int? patternId) {
    final config = textConfigs[textId];
    if (config == null) return;

    final fillPaint = fillId != null ? paints[fillId] : null;
    final strokePaint = strokeId != null ? paints[strokeId] : null;

    final textStyle = ui.TextStyle(
      fontSize: config.fontSize,
      fontFamily: config.fontFamily,
      fontWeight: ui.FontWeight.values[config.fontWeight],
      foreground: fillPaint,
      background: strokePaint,
    );

    final paragraphStyle = ui.ParagraphStyle(
      fontSize: config.fontSize,
      fontFamily: config.fontFamily,
      fontWeight: ui.FontWeight.values[config.fontWeight],
    );

    final builder = ui.ParagraphBuilder(paragraphStyle)
      ..pushStyle(textStyle)
      ..addText(config.text);

    final paragraph = builder.build()
      ..layout(const ui.ParagraphConstraints(width: double.infinity));

    canvas?.save();
    if (_currentTextPosition != null) {
      final transform = _currentTextPosition!.transform;
      if (transform != null) {
        canvas?.transform(transform);
      }
      final double x = _currentTextPosition!.x ?? 0.0;
      final double y = _currentTextPosition!.y ?? 0.0;
      final double dx = _currentTextPosition!.dx ?? 0.0;
      final double dy = _currentTextPosition!.dy ?? 0.0;

      // Adjust anchor multiplier (e.g. for alignment).
      final double xOffset =
          paragraph.maxIntrinsicWidth * config.xAnchorMultiplier;
      canvas?.drawParagraph(paragraph, ui.Offset(x + dx - xOffset, y + dy));
    } else {
      canvas?.drawParagraph(paragraph, ui.Offset.zero);
    }
    canvas?.restore();
  }

  @override
  void onTextPosition(
    int textPositionId,
    double? x,
    double? y,
    double? dx,
    double? dy,
    bool reset,
    Float64List? transform,
  ) {
    textPositions[textPositionId] = _TextPosition(
      x: x,
      y: y,
      dx: dx,
      dy: dy,
      reset: reset,
      transform: transform,
    );
  }

  @override
  void onUpdateTextPosition(int textPositionId) {
    _currentTextPosition = textPositions[textPositionId];
  }

  @override
  void onImage(
    int imageId,
    int format,
    Uint8List data, {
    VectorGraphicsErrorListener? onError,
  }) {
    // Decoding image data to ui.Image.
    ui.instantiateImageCodec(data).then((codec) {
      return codec.getNextFrame();
    }).then((frame) {
      images[imageId] = frame.image;
    }).catchError((Object err, StackTrace? stack) {
      if (onError != null) {
        onError(err, stack);
      }
    });
  }

  @override
  void onDrawImage(
    int imageId,
    double x,
    double y,
    double width,
    double height,
    Float64List? transform,
  ) {
    final image = images[imageId];
    if (image == null) return;

    canvas?.save();
    if (transform != null) {
      canvas?.transform(transform);
    }
    final paint = ui.Paint()..filterQuality = ui.FilterQuality.low;
    canvas?.drawImageRect(
      image,
      ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      ui.Rect.fromLTWH(x, y, width, height),
      paint,
    );
    canvas?.restore();
  }

  @override
  void onPatternStart(
    int patternId,
    double x,
    double y,
    double width,
    double height,
    Float64List transform,
  ) {
    // Basic pattern placeholder; advanced patterns can clip or saveLayer.
  }
}

class _TextConfig {
  final String text;
  final String? fontFamily;
  final double xAnchorMultiplier;
  final int fontWeight;
  final double fontSize;
  final int decoration;
  final int decorationStyle;
  final int decorationColor;

  const _TextConfig({
    required this.text,
    this.fontFamily,
    required this.xAnchorMultiplier,
    required this.fontWeight,
    required this.fontSize,
    required this.decoration,
    required this.decorationStyle,
    required this.decorationColor,
  });
}

class _TextPosition {
  final double? x;
  final double? y;
  final double? dx;
  final double? dy;
  final bool reset;
  final Float64List? transform;

  const _TextPosition({
    this.x,
    this.y,
    this.dx,
    this.dy,
    required this.reset,
    this.transform,
  });
}

extension on ByteBuffer {
  List<ui.Offset> asOffsetList(int pointCount) {
    final Float32List list = asFloat32List();
    final List<ui.Offset> offsets = [];
    for (int i = 0; i < pointCount; i += 2) {
      offsets.add(ui.Offset(list[i], list[i + 1]));
    }
    return offsets;
  }
}
