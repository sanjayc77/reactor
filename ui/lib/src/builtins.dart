import 'dart:ui' as ui;
import 'package:vector_math/vector_math_64.dart' show Matrix4;

enum Axis { horizontal, vertical }

enum MainAxisAlignment {
  start,
  end,
  center,
  spaceBetween,
  spaceAround,
  spaceEvenly,
}

enum CrossAxisAlignment {
  start,
  end,
  center,
  stretch,
}

enum FlexFit {
  tight,
  loose,
}

enum BoxFit {
  fill,
  contain,
  cover,
  fitWidth,
  fitHeight,
  none,
  scaleDown,
}

abstract class LayoutData {
  const LayoutData();
}

class FlexLayoutData extends LayoutData {
  final int flex;
  final FlexFit fit;
  const FlexLayoutData({this.flex = 0, this.fit = FlexFit.loose});
}

/// Constraints for box layout.
class BoxConstraints {
  final double minWidth;
  final double maxWidth;
  final double minHeight;
  final double maxHeight;

  const BoxConstraints({
    this.minWidth = 0.0,
    this.maxWidth = double.infinity,
    this.minHeight = 0.0,
    this.maxHeight = double.infinity,
  });

  BoxConstraints.tight(ui.Size size)
      : minWidth = size.width,
        maxWidth = size.width,
        minHeight = size.height,
        maxHeight = size.height;

  ui.Size constrain(ui.Size size) {
    return ui.Size(
      size.width.clamp(minWidth, maxWidth),
      size.height.clamp(minHeight, maxHeight),
    );
  }

  BoxConstraints loosen() {
    return BoxConstraints(
      minWidth: 0.0,
      maxWidth: maxWidth,
      minHeight: 0.0,
      maxHeight: maxHeight,
    );
  }

  BoxConstraints copyWith({
    double? minWidth,
    double? maxWidth,
    double? minHeight,
    double? maxHeight,
  }) {
    return BoxConstraints(
      minWidth: minWidth ?? this.minWidth,
      maxWidth: maxWidth ?? this.maxWidth,
      minHeight: minHeight ?? this.minHeight,
      maxHeight: maxHeight ?? this.maxHeight,
    );
  }

  @override
  String toString() =>
      'BoxConstraints(w: $minWidth-$maxWidth, h: $minHeight-$maxHeight)';

  BoxConstraints deflate(EdgeInsets edges) {
    final double horizontal = edges.left + edges.right;
    final double vertical = edges.top + edges.bottom;
    return BoxConstraints(
      minWidth: (minWidth - horizontal).clamp(0.0, double.infinity),
      maxWidth: (maxWidth - horizontal).clamp(0.0, double.infinity),
      minHeight: (minHeight - vertical).clamp(0.0, double.infinity),
      maxHeight: (maxHeight - vertical).clamp(0.0, double.infinity),
    );
  }
}

class EdgeInsets {
  final double left;
  final double top;
  final double right;
  final double bottom;

  const EdgeInsets.fromLTRB(this.left, this.top, this.right, this.bottom);

  const EdgeInsets.all(double value)
      : left = value,
        top = value,
        right = value,
        bottom = value;

  const EdgeInsets.symmetric({double vertical = 0.0, double horizontal = 0.0})
      : left = horizontal,
        top = vertical,
        right = horizontal,
        bottom = vertical;

  const EdgeInsets.only({
    this.left = 0.0,
    this.top = 0.0,
    this.right = 0.0,
    this.bottom = 0.0,
  });

  ui.Size get collapsedSize => ui.Size(left + right, top + bottom);
}

class Alignment {
  final double x;
  final double y;

  const Alignment(this.x, this.y);

  static const Alignment topLeft = Alignment(-1.0, -1.0);
  static const Alignment topCenter = Alignment(0.0, -1.0);
  static const Alignment topRight = Alignment(1.0, -1.0);
  static const Alignment centerLeft = Alignment(-1.0, 0.0);
  static const Alignment center = Alignment(0.0, 0.0);
  static const Alignment centerRight = Alignment(1.0, 0.0);
  static const Alignment bottomLeft = Alignment(-1.0, 1.0);
  static const Alignment bottomCenter = Alignment(0.0, 1.0);
  static const Alignment bottomRight = Alignment(1.0, 1.0);

  ui.Offset resolve(ui.Size size) {
    final double centerX = size.width / 2.0;
    final double centerY = size.height / 2.0;
    return ui.Offset(
      centerX + x * centerX,
      centerY + y * centerY,
    );
  }

  ui.Offset withinRect(ui.Rect rect) {
    final double halfWidth = rect.width / 2.0;
    final double halfHeight = rect.height / 2.0;
    return ui.Offset(
      rect.left + halfWidth + x * halfWidth,
      rect.top + halfHeight + y * halfHeight,
    );
  }
}

class BorderRadius {
  final double topLeft;
  final double topRight;
  final double bottomLeft;
  final double bottomRight;

  const BorderRadius.all(double radius)
      : topLeft = radius,
        topRight = radius,
        bottomLeft = radius,
        bottomRight = radius;

  const BorderRadius.only({
    this.topLeft = 0.0,
    this.topRight = 0.0,
    this.bottomLeft = 0.0,
    this.bottomRight = 0.0,
  });

  const BorderRadius.circular(double radius) : this.all(radius);

  static const BorderRadius zero = BorderRadius.all(0.0);

  ui.RRect toRRect(ui.Rect rect) {
    return ui.RRect.fromRectAndCorners(
      rect,
      topLeft: ui.Radius.circular(topLeft),
      topRight: ui.Radius.circular(topRight),
      bottomLeft: ui.Radius.circular(bottomLeft),
      bottomRight: ui.Radius.circular(bottomRight),
    );
  }
}

class BoxShadow {
  final ui.Color color;
  final ui.Offset offset;
  final double blurRadius;
  final double spreadRadius;

  const BoxShadow({
    this.color = const ui.Color(0xFF000000),
    this.offset = const ui.Offset(0, 0),
    this.blurRadius = 0.0,
    this.spreadRadius = 0.0,
  });

  ui.Paint toPaint() {
    return ui.Paint()
      ..color = color
      ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, blurRadius);
  }
}

abstract class DecorationGradient {
  const DecorationGradient();
  ui.Paint toPaint(ui.Rect rect);
}

class LinearGradient extends DecorationGradient {
  final List<ui.Color> colors;
  final List<double>? stops;
  final Alignment begin;
  final Alignment end;
  final ui.TileMode tileMode;

  const LinearGradient({
    required this.colors,
    this.stops,
    this.begin = Alignment.centerLeft,
    this.end = Alignment.centerRight,
    this.tileMode = ui.TileMode.clamp,
  });

  @override
  ui.Paint toPaint(ui.Rect rect) {
    return ui.Paint()
      ..shader = ui.Gradient.linear(
        begin.withinRect(rect),
        end.withinRect(rect),
        colors,
        stops,
        tileMode,
      );
  }
}

class BoxDecoration {
  final ui.Color? color;
  final DecorationGradient? gradient;
  final BorderRadius? borderRadius;
  final List<BoxShadow>? boxShadow;
  final Border? border;

  const BoxDecoration({
    this.color,
    this.gradient,
    this.borderRadius,
    this.boxShadow,
    this.border,
  });
}

class BorderSide {
  final ui.Color color;
  final double width;

  const BorderSide({
    this.color = const ui.Color(0xFF000000),
    this.width = 0.0,
  });

  static const none = BorderSide(width: 0.0);

  bool get isVisible => width > 0;
}

class Border {
  final BorderSide top;
  final BorderSide right;
  final BorderSide bottom;
  final BorderSide left;

  const Border({
    this.top = BorderSide.none,
    this.right = BorderSide.none,
    this.bottom = BorderSide.none,
    this.left = BorderSide.none,
  });

  Border.all({
    ui.Color color = const ui.Color(0xFF000000),
    double width = 1.0,
  })  : top = BorderSide(color: color, width: width),
        right = BorderSide(color: color, width: width),
        bottom = BorderSide(color: color, width: width),
        left = BorderSide(color: color, width: width);

  const Border.symmetric({
    BorderSide vertical = BorderSide.none,
    BorderSide horizontal = BorderSide.none,
  })  : top = vertical,
        bottom = vertical,
        left = horizontal,
        right = horizontal;

  const Border.only({
    this.top = BorderSide.none,
    this.right = BorderSide.none,
    this.bottom = BorderSide.none,
    this.left = BorderSide.none,
  });

  bool get isUniform =>
      top.color == right.color &&
      top.color == bottom.color &&
      top.color == left.color &&
      top.width == right.width &&
      top.width == bottom.width &&
      top.width == left.width;
}

typedef DrawCallback = void Function(
    ui.Canvas canvas, ui.Offset offset, Layout layout);

typedef LayoutCallback = Layout Function(List<Layout> children);

/// The result of a layout pass.
class Layout {
  final ui.Size size;
  final ui.Offset offset;
  final List<Layout>? children;
  final LayoutData? data;
  final DrawCallback? draw;

  final Matrix4? transform;
  final double? opacity;

  const Layout({
    required this.size,
    this.offset = const ui.Offset(0, 0),
    this.children,
    this.data,
    this.draw,
    this.transform,
    this.opacity,
  });

  Layout copyWith({
    ui.Size? size,
    ui.Offset? offset,
    List<Layout>? children,
    LayoutData? data,
    DrawCallback? draw,
    Matrix4? transform,
    double? opacity,
  }) {
    return Layout(
      size: size ?? this.size,
      offset: offset ?? this.offset,
      children: children ?? this.children,
      data: data ?? this.data,
      draw: draw ?? this.draw,
      transform: transform ?? this.transform,
      opacity: opacity ?? this.opacity,
    );
  }
}

/// A style that defines how text should be rendered.
class TextStyle {
  final ui.Color? color;
  final String? fontFamily;
  final double? fontSize;
  final ui.FontWeight? fontWeight;
  final ui.FontStyle? fontStyle;
  final double? height;
  final double? letterSpacing;

  const TextStyle({
    this.color,
    this.fontFamily,
    this.fontSize,
    this.fontWeight,
    this.fontStyle,
    this.height,
    this.letterSpacing,
  });

  TextStyle copyWith({
    ui.Color? color,
    String? fontFamily,
    double? fontSize,
    ui.FontWeight? fontWeight,
    ui.FontStyle? fontStyle,
    double? height,
    double? letterSpacing,
  }) {
    return TextStyle(
      color: color ?? this.color,
      fontFamily: fontFamily ?? this.fontFamily,
      fontSize: fontSize ?? this.fontSize,
      fontWeight: fontWeight ?? this.fontWeight,
      fontStyle: fontStyle ?? this.fontStyle,
      height: height ?? this.height,
      letterSpacing: letterSpacing ?? this.letterSpacing,
    );
  }

  TextStyle merge(TextStyle? other) {
    if (other == null) return this;
    return copyWith(
      color: other.color,
      fontFamily: other.fontFamily,
      fontSize: other.fontSize,
      fontWeight: other.fontWeight,
      fontStyle: other.fontStyle,
      height: other.height,
      letterSpacing: other.letterSpacing,
    );
  }
}

/// A node in a tree of text spans.
class TextSpan {
  final String? text;
  final TextStyle? style;
  final List<TextSpan>? children;

  const TextSpan({
    this.text,
    this.style,
    this.children,
  });
}
