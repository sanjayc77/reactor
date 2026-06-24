import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_svg/src/listener.dart';
import 'package:vector_graphics_codec/vector_graphics_codec.dart';
import 'spec.dart';

final _pathCache = Expando<ui.Path>();
final _paintCache = Expando<ui.Paint>();

ui.Path _getDecodedPath(LeafElementSpec spec) {
  final cached = _pathCache[spec];
  if (cached != null) return cached;

  final listener = ReactorVectorGraphicsListener();
  VectorGraphicsCodec().decode(ByteData.sublistView(spec.bytecode), listener);

  final path = listener.paths.values.isNotEmpty
      ? listener.paths.values.first
      : ui.Path();
  _pathCache[spec] = path;
  return path;
}

ui.Paint _getDecodedPaint(LeafElementSpec spec) {
  final cached = _paintCache[spec];
  if (cached != null) return cached;

  final listener = ReactorVectorGraphicsListener();
  VectorGraphicsCodec().decode(ByteData.sublistView(spec.bytecode), listener);

  final paint = listener.paints.values.isNotEmpty
      ? listener.paints.values.first
      : (ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = ui.StrokeCap.round
        ..strokeJoin = ui.StrokeJoin.round);
  _paintCache[spec] = paint;
  return paint;
}

ui.Offset _resolvePivot(
  ElementSpec spec,
  ui.Path? path,
  double defaultPivotX,
  double defaultPivotY,
) {
  double pivotX = defaultPivotX;
  double pivotY = defaultPivotY;

  if (spec.originX != null) pivotX = spec.originX!;
  if (spec.originY != null) pivotY = spec.originY!;

  final originStr = spec.transformOrigin;
  if (originStr != null) {
    double boxLeft = 0.0;
    double boxTop = 0.0;
    double boxWidth = defaultPivotX * 2.0;
    double boxHeight = defaultPivotY * 2.0;

    if (path != null) {
      final bounds = path.getBounds();
      boxLeft = bounds.left;
      boxTop = bounds.top;
      boxWidth = bounds.width;
      boxHeight = bounds.height;
      pivotX = boxLeft + boxWidth / 2.0;
      pivotY = boxTop + boxHeight / 2.0;
    }

    if (originStr == 'center') {
      // already set to center
    } else {
      final parts = originStr.trim().split(RegExp(r'\s+'));
      if (parts.length == 1) {
        final part = parts[0];
        if (part == 'center') {
          // already set
        } else if (part == 'left') {
          pivotX = boxLeft;
        } else if (part == 'right') {
          pivotX = boxLeft + boxWidth;
        } else if (part == 'top') {
          pivotY = boxTop;
        } else if (part == 'bottom') {
          pivotY = boxTop + boxHeight;
        } else if (part.endsWith('%')) {
          final pct =
              (double.tryParse(part.replaceAll('%', '')) ?? 50.0) / 100.0;
          pivotX = boxLeft + pct * boxWidth;
        } else {
          pivotX = double.tryParse(part.replaceAll('px', '')) ?? pivotX;
        }
      } else if (parts.length >= 2) {
        final p0 = parts[0];
        final p1 = parts[1];

        if (p0 == 'center') {
          pivotX = boxLeft + boxWidth / 2.0;
        } else if (p0 == 'left') {
          pivotX = boxLeft;
        } else if (p0 == 'right') {
          pivotX = boxLeft + boxWidth;
        } else if (p0.endsWith('%')) {
          final pct = (double.tryParse(p0.replaceAll('%', '')) ?? 50.0) / 100.0;
          pivotX = boxLeft + pct * boxWidth;
        } else {
          pivotX = double.tryParse(p0.replaceAll('px', '')) ?? pivotX;
        }

        if (p1 == 'center') {
          pivotY = boxTop + boxHeight / 2.0;
        } else if (p1 == 'top') {
          pivotY = boxTop;
        } else if (p1 == 'bottom') {
          pivotY = boxTop + boxHeight;
        } else if (p1.endsWith('%')) {
          final pct = (double.tryParse(p1.replaceAll('%', '')) ?? 50.0) / 100.0;
          pivotY = boxTop + pct * boxHeight;
        } else {
          pivotY = double.tryParse(p1.replaceAll('px', '')) ?? pivotY;
        }
      }
    }
  }

  return ui.Offset(pivotX, pivotY);
}

ui.Path _getTransformedPath(
  LeafElementSpec childSpec,
  Map<dynamic, MotionProps> playerState,
  double defaultPivotX,
  double defaultPivotY,
) {
  final path = _getDecodedPath(childSpec);
  final props = playerState[childSpec.id] ?? const MotionProps();

  final hasTransform = props.x != null ||
      props.y != null ||
      props.z != null ||
      props.scale != null ||
      props.scaleX != null ||
      props.scaleY != null ||
      props.rotateX != null ||
      props.rotateY != null ||
      props.rotateZ != null ||
      props.rotate != null;

  if (!hasTransform) return path;

  final pivot = _resolvePivot(childSpec, path, defaultPivotX, defaultPivotY);
  final double pivotX = pivot.dx;
  final double pivotY = pivot.dy;

  final matrix = Matrix4.identity();
  matrix.translateByDouble(pivotX, pivotY, 0.0, 1.0);

  final tx = props.x ?? 0.0;
  final ty = props.y ?? 0.0;
  if (tx != 0.0 || ty != 0.0) {
    matrix.translateByDouble(tx, ty, 0.0, 1.0);
  }

  final rz = props.rotateZ ?? props.rotate ?? 0.0;
  if (rz != 0.0) {
    matrix.rotateZ(rz * math.pi / 180.0);
  }

  final s = props.scale;
  if (s != null) {
    matrix.scaleByDouble(s, s, 1.0, 1.0);
  } else {
    final sx = props.scaleX ?? 1.0;
    final sy = props.scaleY ?? 1.0;
    if (sx != 1.0 || sy != 1.0) {
      matrix.scaleByDouble(sx, sy, 1.0, 1.0);
    }
  }

  matrix.translateByDouble(-pivotX, -pivotY, 0.0, 1.0);

  return path.transform(matrix.storage);
}

class ItshoverStaticPainter extends Painter {
  final AnimatedIconSpec spec;
  final ui.Color? color;
  final double? strokeWidth;

  const ItshoverStaticPainter({
    required this.spec,
    this.color,
    this.strokeWidth,
  });

  @override
  void draw(
      PaintContext ctx, ui.Offset offset, Layout layout) {
    final canvas = ctx.canvas;
    final theme = ctx.theme;
    canvas.save();
    canvas.translate(offset.dx, offset.dy);

    final parts = spec.viewBox.trim().split(RegExp(r'\s+|,+'));
    final double designWidth =
        parts.length >= 4 ? (double.tryParse(parts[2]) ?? 24.0) : 24.0;
    final double designHeight =
        parts.length >= 4 ? (double.tryParse(parts[3]) ?? 24.0) : 24.0;

    final double layoutWidth = layout.size.width;
    final double layoutHeight = layout.size.height;
    if (layoutWidth != designWidth || layoutHeight != designHeight) {
      canvas.scale(layoutWidth / designWidth, layoutHeight / designHeight);
    }

    final drawColor = theme.resolve(color ??
        theme.textTheme.bodyMedium.color ??
        const ui.Color(0xFF000000));

    for (final el in spec.elements) {
      _drawElementStatic(canvas, el, drawColor, strokeWidth);
    }

    canvas.restore();
  }

  void _drawElementStatic(
    ui.Canvas canvas,
    ElementSpec spec,
    ui.Color overrideColor,
    double? overrideStrokeWidth,
  ) {
    if (spec.type == ElementType.defs || spec.type == ElementType.clipPath) {
      return;
    }

    final clipPathId = spec.clipPath;
    final bool hasClip = clipPathId != null;
    if (hasClip) {
      canvas.save();
      final clipSpec = this.spec.findElement(clipPathId);
      if (clipSpec is GroupSpec) {
        final clipPath = ui.Path();
        for (final child in clipSpec.children) {
          if (child is LeafElementSpec) {
            clipPath.addPath(_getDecodedPath(child), ui.Offset.zero);
          }
        }
        canvas.clipPath(clipPath);
      }
    }

    if (spec is GroupSpec) {
      for (final child in spec.children) {
        _drawElementStatic(canvas, child, overrideColor, overrideStrokeWidth);
      }
    } else if (spec is LeafElementSpec) {
      final path = _getDecodedPath(spec);
      final paint = _getDecodedPaint(spec);

      final drawPaint = ui.Paint()
        ..style = paint.style
        ..strokeWidth = overrideStrokeWidth ?? paint.strokeWidth
        ..strokeCap = paint.strokeCap
        ..strokeJoin = paint.strokeJoin
        ..color = overrideColor;

      canvas.drawPath(path, drawPaint);
    }

    if (hasClip) {
      canvas.restore();
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ItshoverStaticPainter &&
          spec == other.spec &&
          color == other.color &&
          strokeWidth == other.strokeWidth);

  @override
  int get hashCode => Object.hash(spec, color, strokeWidth);
}

class ItshoverAnimatedPainter extends Painter {
  final AnimatedIconSpec spec;
  final Map<dynamic, MotionProps> playerState;
  final ui.Color? color;
  final double? strokeWidth;

  const ItshoverAnimatedPainter({
    required this.spec,
    required this.playerState,
    this.color,
    this.strokeWidth,
  });

  @override
  void draw(
      PaintContext ctx, ui.Offset offset, Layout layout) {
    final canvas = ctx.canvas;
    final theme = ctx.theme;
    canvas.save();
    canvas.translate(offset.dx, offset.dy);

    final parts = spec.viewBox.trim().split(RegExp(r'\s+|,+'));
    final double designWidth =
        parts.length >= 4 ? (double.tryParse(parts[2]) ?? 24.0) : 24.0;
    final double designHeight =
        parts.length >= 4 ? (double.tryParse(parts[3]) ?? 24.0) : 24.0;
    final double defaultPivotX = designWidth / 2.0;
    final double defaultPivotY = designHeight / 2.0;

    final double layoutWidth = layout.size.width;
    final double layoutHeight = layout.size.height;
    if (layoutWidth != designWidth || layoutHeight != designHeight) {
      canvas.scale(layoutWidth / designWidth, layoutHeight / designHeight);
    }

    // Apply root animations if any
    // The registry enums have a 'root' key
    final rootKey = _findRootKey();
    final rootProps = rootKey != null ? playerState[rootKey] : null;
    final rootOpacity = rootProps?.opacity ?? 1.0;

    if (rootProps != null) {
      _applyTransforms(canvas, rootProps, defaultPivotX, defaultPivotY);
    }

    final drawColor = theme.resolve(color ??
        theme.textTheme.bodyMedium.color ??
        const ui.Color(0xFF000000));

    if (rootOpacity < 1.0) {
      canvas.saveLayer(
        null,
        ui.Paint()..color = ui.Color.fromRGBO(0, 0, 0, rootOpacity),
      );
    }

    for (final el in spec.elements) {
      _drawElementAnimated(
          canvas, el, drawColor, strokeWidth, defaultPivotX, defaultPivotY);
    }

    if (rootOpacity < 1.0) {
      canvas.restore();
    }

    canvas.restore();
  }

  dynamic _findRootKey() {
    // Search the playerState keys for the enum value named 'root'
    for (final key in playerState.keys) {
      if (key is Enum && key.name == 'root') {
        return key;
      }
    }
    return null;
  }

  void _applyTransforms(ui.Canvas canvas, MotionProps props,
      double defaultPivotX, double defaultPivotY) {
    final hasTransform = props.x != null ||
        props.y != null ||
        props.z != null ||
        props.scale != null ||
        props.scaleX != null ||
        props.scaleY != null ||
        props.rotateX != null ||
        props.rotateY != null ||
        props.rotateZ != null ||
        props.rotate != null;

    if (!hasTransform) return;

    canvas.translate(defaultPivotX, defaultPivotY);

    final tx = props.x ?? 0.0;
    final ty = props.y ?? 0.0;
    if (tx != 0.0 || ty != 0.0) {
      canvas.translate(tx, ty);
    }

    final rz = props.rotateZ ?? props.rotate ?? 0.0;
    if (rz != 0.0) {
      canvas.rotate(rz * math.pi / 180.0);
    }

    final s = props.scale;
    if (s != null) {
      canvas.scale(s, s);
    } else {
      final sx = props.scaleX ?? 1.0;
      final sy = props.scaleY ?? 1.0;
      if (sx != 1.0 || sy != 1.0) {
        canvas.scale(sx, sy);
      }
    }

    canvas.translate(-defaultPivotX, -defaultPivotY);
  }

  void _drawElementAnimated(
    ui.Canvas canvas,
    ElementSpec spec,
    ui.Color overrideColor,
    double? overrideStrokeWidth,
    double defaultPivotX,
    double defaultPivotY,
  ) {
    final props = playerState[spec.id] ?? const MotionProps();
    final opacity = props.opacity ?? 1.0;
    if (opacity <= 0.0) return;

    if (spec.type == ElementType.defs || spec.type == ElementType.clipPath) {
      return;
    }

    canvas.save();

    final clipPathId = spec.clipPath;
    if (clipPathId != null) {
      final clipSpec = this.spec.findElement(clipPathId);
      if (clipSpec is GroupSpec) {
        final clipPath = ui.Path();
        for (final child in clipSpec.children) {
          if (child is LeafElementSpec) {
            clipPath.addPath(
                _getTransformedPath(
                    child, playerState, defaultPivotX, defaultPivotY),
                ui.Offset.zero);
          }
        }
        canvas.clipPath(clipPath);
      }
    }

    // Calculate pivot
    final pivot = _resolvePivot(
      spec,
      spec is LeafElementSpec ? _getDecodedPath(spec) : null,
      defaultPivotX,
      defaultPivotY,
    );
    final double pivotX = pivot.dx;
    final double pivotY = pivot.dy;

    _applyTransforms(canvas, props, pivotX, pivotY);

    if (spec is GroupSpec) {
      if (opacity < 1.0) {
        canvas.saveLayer(
          null,
          ui.Paint()..color = ui.Color.fromRGBO(0, 0, 0, opacity),
        );
      }

      for (final child in spec.children) {
        _drawElementAnimated(canvas, child, overrideColor, overrideStrokeWidth,
            defaultPivotX, defaultPivotY);
      }

      if (opacity < 1.0) {
        canvas.restore();
      }
    } else if (spec is LeafElementSpec) {
      final path = _getDecodedPath(spec);
      final paint = _getDecodedPaint(spec);

      final drawPaint = ui.Paint()
        ..style = paint.style
        ..strokeWidth = overrideStrokeWidth ?? paint.strokeWidth
        ..strokeCap = paint.strokeCap
        ..strokeJoin = paint.strokeJoin
        ..color = overrideColor.withValues(alpha: opacity);

      // Support pathLength slicing
      final pathLengthFactor = props.pathLength ?? 1.0;
      ui.Path drawPath = path;

      if (pathLengthFactor < 1.0) {
        final metrics = path.computeMetrics();
        final slicedPath = ui.Path();
        for (final metric in metrics) {
          final double segmentLength = metric.length * pathLengthFactor;
          slicedPath.addPath(
            metric.extractPath(0.0, segmentLength),
            ui.Offset.zero,
          );
        }
        drawPath = slicedPath;
      }

      canvas.drawPath(drawPath, drawPaint);
    }

    canvas.restore();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ItshoverAnimatedPainter &&
          spec == other.spec &&
          playerState == other.playerState &&
          color == other.color &&
          strokeWidth == other.strokeWidth);

  @override
  int get hashCode => Object.hash(spec, playerState, color, strokeWidth);
}
