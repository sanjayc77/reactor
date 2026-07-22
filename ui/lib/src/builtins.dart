import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import 'package:vector_math/vector_math_64.dart' show Matrix4, Vector3;

enum Axis { horizontal, vertical }

enum MainAxisAlignment {
  start,
  end,
  center,
  spaceBetween,
  spaceAround,
  spaceEvenly,
}

enum CrossAxisAlignment { start, end, center, stretch }

enum FlexFit { tight, loose }

enum BoxFit { fill, contain, cover, fitWidth, fitHeight, none, scaleDown }

sealed class LayoutData {
  const LayoutData();
}

/// Layout data used to associate positioning constraints with an overlay.
class OverlayLayoutData extends LayoutData {
  /// The anchor fiber that this overlay layout is anchored to.
  final IFiber anchorFiber;

  /// The overlay positioning strategy (typically an instance of
  /// [OverlayPosition]).
  final dynamic position;

  /// Creates a new [OverlayLayoutData].
  const OverlayLayoutData({required this.anchorFiber, required this.position});
}

class StackLayoutData extends LayoutData {
  final double? left;
  final double? top;
  final double? right;
  final double? bottom;
  final double? width;
  final double? height;
  const StackLayoutData({
    this.left,
    this.top,
    this.right,
    this.bottom,
    this.width,
    this.height,
  });

  @override
  String toString() =>
      'StackLayoutData(l: $left, t: $top, r: $right, '
      'b: $bottom, w: $width, h: $height)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StackLayoutData &&
          left == other.left &&
          top == other.top &&
          right == other.right &&
          bottom == other.bottom &&
          width == other.width &&
          height == other.height;

  @override
  int get hashCode => Object.hash(left, top, right, bottom, width, height);
}

class FlexLayoutData extends LayoutData {
  final int flex;
  final FlexFit fit;
  const FlexLayoutData({this.flex = 0, this.fit = FlexFit.loose});

  @override
  String toString() => 'FlexLayoutData(flex: $flex, fit: $fit)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FlexLayoutData && flex == other.flex && fit == other.fit;

  @override
  int get hashCode => Object.hash(flex, fit);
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

  ui.Size get maxSize => ui.Size(maxWidth, maxHeight);

  BoxConstraints loosen() {
    return BoxConstraints(
      minWidth: 0.0,
      maxWidth: maxWidth,
      minHeight: 0.0,
      maxHeight: maxHeight,
    );
  }

  /// Returns a new box constraints that respects both the constraints of this
  /// object and the given [other] constraints.
  BoxConstraints enforce(BoxConstraints other) {
    return BoxConstraints(
      minWidth: minWidth.clamp(other.minWidth, other.maxWidth),
      maxWidth: maxWidth.clamp(other.minWidth, other.maxWidth),
      minHeight: minHeight.clamp(other.minHeight, other.maxHeight),
      maxHeight: maxHeight.clamp(other.minHeight, other.maxHeight),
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

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! BoxConstraints) return false;
    return other.minWidth == minWidth &&
        other.maxWidth == maxWidth &&
        other.minHeight == minHeight &&
        other.maxHeight == maxHeight;
  }

  @override
  int get hashCode => Object.hash(minWidth, maxWidth, minHeight, maxHeight);
}

/// The context used to pass [BoxConstraints] down the component tree.
final constraintsContext = createContext<BoxConstraints>(
  const BoxConstraints(),
  'ConstraintsContext',
);

class EdgeInsets {
  static const EdgeInsets zero = EdgeInsets.all(0.0);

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

  @override
  String toString() => 'EdgeInsets($left, $top, $right, $bottom)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EdgeInsets &&
          left == other.left &&
          top == other.top &&
          right == other.right &&
          bottom == other.bottom;

  @override
  int get hashCode => Object.hash(left, top, right, bottom);
}

class Alignment {
  final double x;
  final double y;

  const Alignment(this.x, this.y);

  static const Alignment topLeft = Alignment(0.0, 0.0);
  static const Alignment topCenter = Alignment(0.5, 0.0);
  static const Alignment topRight = Alignment(1.0, 0.0);
  static const Alignment centerLeft = Alignment(0.0, 0.5);
  static const Alignment center = Alignment(0.5, 0.5);
  static const Alignment centerRight = Alignment(1.0, 0.5);
  static const Alignment bottomLeft = Alignment(0.0, 1.0);
  static const Alignment bottomCenter = Alignment(0.5, 1.0);
  static const Alignment bottomRight = Alignment(1.0, 1.0);

  ui.Offset resolve(ui.Size size) {
    return ui.Offset(x * size.width, y * size.height);
  }

  ui.Offset withinRect(ui.Rect rect) {
    return ui.Offset(rect.left + x * rect.width, rect.top + y * rect.height);
  }

  @override
  String toString() => 'Alignment($x, $y)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Alignment && x == other.x && y == other.y;

  @override
  int get hashCode => Object.hash(x, y);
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

  @override
  String toString() =>
      'BorderRadius($topLeft, $topRight, $bottomLeft, $bottomRight)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BorderRadius &&
          topLeft == other.topLeft &&
          topRight == other.topRight &&
          bottomLeft == other.bottomLeft &&
          bottomRight == other.bottomRight;

  @override
  int get hashCode => Object.hash(topLeft, topRight, bottomLeft, bottomRight);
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

  @override
  String toString() =>
      'BoxShadow(color: $color, offset: $offset, '
      'blur: $blurRadius, spread: $spreadRadius)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BoxShadow &&
          color == other.color &&
          offset == other.offset &&
          blurRadius == other.blurRadius &&
          spreadRadius == other.spreadRadius;

  @override
  int get hashCode => Object.hash(color, offset, blurRadius, spreadRadius);
}

sealed class DecorationGradient {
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

  @override
  String toString() =>
      'BoxDecoration(color: $color, border: $border, '
      'borderRadius: $borderRadius, boxShadow: $boxShadow, '
      'gradient: $gradient)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BoxDecoration &&
          color == other.color &&
          gradient == other.gradient &&
          borderRadius == other.borderRadius &&
          Object.hashAll(boxShadow ?? []) ==
              Object.hashAll(other.boxShadow ?? []) &&
          border == other.border;

  @override
  int get hashCode => Object.hash(
    color,
    gradient,
    borderRadius,
    Object.hashAll(boxShadow ?? []),
    border,
  );
}

class BorderSide {
  final ui.Color color;
  final double width;

  const BorderSide({this.color = const ui.Color(0xFF000000), this.width = 0.0});

  static const none = BorderSide(width: 0.0);

  bool get isVisible => width > 0 && color.a > 0;

  @override
  String toString() => 'BorderSide(color: $color, width: $width)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BorderSide && color == other.color && width == other.width;

  @override
  int get hashCode => Object.hash(color, width);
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

  Border.all({ui.Color color = const ui.Color(0xFF000000), double width = 1.0})
    : top = BorderSide(color: color, width: width),
      right = BorderSide(color: color, width: width),
      bottom = BorderSide(color: color, width: width),
      left = BorderSide(color: color, width: width);

  const Border.symmetric({
    BorderSide vertical = BorderSide.none,
    BorderSide horizontal = BorderSide.none,
  }) : top = vertical,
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

  @override
  String toString() =>
      'Border(top: $top, right: $right, bottom: $bottom, left: $left)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Border &&
          top == other.top &&
          right == other.right &&
          bottom == other.bottom &&
          left == other.left;

  @override
  int get hashCode => Object.hash(top, right, bottom, left);
}

typedef DrawCallback =
    void Function(
      ui.Canvas canvas,
      ui.Offset offset,
      Layout layout,
      ThemeData theme,
    );

abstract class LayoutDelegate {
  const LayoutDelegate();

  Record? get props => null;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other.runtimeType != runtimeType) return false;
    final otherDelegate = other as LayoutDelegate;
    return props == otherDelegate.props;
  }

  @override
  int get hashCode => Object.hash(runtimeType, props);

  Layout performLayout(BoxConstraints constraints, List<Layout> children);
}

class PassthroughLayoutDelegate extends LayoutDelegate {
  const PassthroughLayoutDelegate();

  @override
  Layout performLayout(BoxConstraints constraints, List<Layout> children) {
    if (children.isEmpty) return const Layout(size: ui.Size.zero);
    return children.first;
  }
}

class FillLayoutDelegate extends LayoutDelegate {
  const FillLayoutDelegate();

  @override
  Layout performLayout(BoxConstraints constraints, List<Layout> children) {
    return Layout(
      size: constraints.maxSize,
      children: children.isNotEmpty
          ? [children.first.copyWith(offset: ui.Offset.zero)]
          : null,
    );
  }
}

class FixedSizeLayoutDelegate extends LayoutDelegate {
  final ui.Size size;

  const FixedSizeLayoutDelegate(this.size);

  @override
  get props => (size,);

  @override
  Layout performLayout(BoxConstraints constraints, List<Layout> children) {
    return Layout(
      size: size,
      children: children.isNotEmpty
          ? [children.first.copyWith(offset: ui.Offset.zero)]
          : null,
    );
  }
}

bool listEquals<T>(List<T>? a, List<T>? b) {
  if (identical(a, b)) return true;
  if (a == null || b == null) return false;
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

abstract class PaintContext {
  ui.Canvas get canvas;
  ThemeData get theme;
  set theme(ThemeData value);
  void addTexture(int textureId, ui.Offset offset, ui.Size size);
  void pushTransform(Matrix4 transform);
  void pushOpacity(double opacity, {ui.Rect? bounds});
  void pop();
}

class CanvasPaintContext implements PaintContext {
  @override
  final ui.Canvas canvas;

  @override
  ThemeData theme;

  CanvasPaintContext(this.canvas, this.theme);

  @override
  void addTexture(int textureId, ui.Offset offset, ui.Size size) {
    // External textures cannot be drawn into a picture/canvas directly.
  }

  @override
  void pushTransform(Matrix4 transform) {
    canvas.save();
    canvas.transform(transform.storage);
  }

  @override
  void pushOpacity(double opacity, {ui.Rect? bounds}) {
    if (opacity >= 1.0) {
      canvas.save();
      return;
    }
    final paint = ui.Paint();
    paint.color = ui.Color.fromRGBO(0, 0, 0, opacity);
    canvas.saveLayer(bounds, paint);
  }

  @override
  void pop() {
    canvas.restore();
  }
}

class ScenePaintContext implements PaintContext {
  final ui.SceneBuilder scene;

  @override
  ThemeData theme;

  ui.PictureRecorder? _recorder;
  ui.Canvas? _canvas;

  ScenePaintContext(this.scene, this.theme);

  @override
  ui.Canvas get canvas {
    if (_canvas == null) {
      _recorder = ui.PictureRecorder();
      _canvas = ui.Canvas(_recorder!);
    }
    return _canvas!;
  }

  void _flush() {
    final canvas = _canvas;
    final recorder = _recorder;
    if (canvas != null && recorder != null) {
      final picture = recorder.endRecording();
      scene.addPicture(ui.Offset.zero, picture);
      _canvas = null;
      _recorder = null;
    }
  }

  @override
  void addTexture(int textureId, ui.Offset offset, ui.Size size) {
    _flush();
    scene.addTexture(
      textureId,
      offset: offset,
      width: size.width,
      height: size.height,
    );
  }

  @override
  void pushTransform(Matrix4 transform) {
    _flush();
    scene.pushTransform(transform.storage);
  }

  @override
  void pushOpacity(double opacity, {ui.Rect? bounds}) {
    _flush();
    final int alpha = (opacity.clamp(0.0, 1.0) * 255.0).round();
    scene.pushOpacity(alpha);
  }

  @override
  void pop() {
    _flush();
    scene.pop();
  }

  void close() {
    _flush();
  }
}

abstract class Painter {
  const Painter();

  Record? get props => null;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other.runtimeType != runtimeType) return false;
    final otherPainter = other as Painter;
    return props == otherPainter.props;
  }

  @override
  int get hashCode => Object.hash(runtimeType, props);

  void draw(PaintContext ctx, ui.Offset offset, Layout layout);
}

class HitEntry {
  final Layout layout;
  final ui.Offset localPosition;
  final ui.Offset untransformedLocalPosition;

  const HitEntry(
    this.layout,
    this.localPosition, {
    ui.Offset? untransformedLocalPosition,
  }) : untransformedLocalPosition = untransformedLocalPosition ?? localPosition;
}

/// The result of a layout pass.
class Layout {
  final ui.Size size;
  final ui.Offset offset;
  final List<Layout>? children;
  final LayoutData? data;
  final ui.Path? shape;

  final Matrix4? transform;
  final double? opacity;
  final bool isLayer;
  final ThemeData? theme;
  final Painter? painter;
  final IFiber? fiber;
  final bool paintChildren;
  final bool hitTestable;

  const Layout({
    required this.size,
    this.offset = const ui.Offset(0, 0),
    this.children,
    this.data,
    this.shape,
    this.transform,
    this.opacity,
    this.isLayer = false,
    this.theme,
    this.painter,
    this.fiber,
    this.paintChildren = true,
    this.hitTestable = true,
  });

  void draw(PaintContext ctx, ui.Offset offset, Layout layout) {
    painter?.draw(ctx, offset, layout);
  }

  bool hitTest(ui.Offset point, List<HitEntry> path) {
    if (hitTestable == false) return false;
    if (opacity != null && opacity! <= 0.0) return false;

    // 1. Translate by offset
    ui.Offset localPoint = point - offset;
    final ui.Offset untransformedPoint = localPoint;

    // 2. Apply transform if present
    if (transform != null) {
      final Matrix4 inverse = Matrix4.identity();
      final double det = inverse.copyInverse(transform!);
      if (det != 0.0) {
        final Vector3 local3 = inverse.transform3(
          Vector3(localPoint.dx, localPoint.dy, 0.0),
        );
        localPoint = ui.Offset(local3.x, local3.y);
      } else {
        return false;
      }
    }

    // 3. Check bounds
    final ui.Rect bounds = ui.Offset.zero & size;
    if (!bounds.contains(localPoint)) {
      return false;
    }
    if (shape != null && !shape!.contains(localPoint)) {
      return false;
    }

    // 4. Hit-test children in reverse paint order (last painted child on top)
    if (children != null) {
      for (final child in children!.reversed) {
        if (child.hitTest(localPoint, path)) {
          break;
        }
      }
    }

    // 5. Add current node to path
    path.add(
      HitEntry(
        this,
        localPoint,
        untransformedLocalPosition: untransformedPoint,
      ),
    );
    return true;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Layout) return false;
    return size == other.size &&
        offset == other.offset &&
        listEquals(children, other.children) &&
        data == other.data &&
        transform == other.transform &&
        opacity == other.opacity &&
        isLayer == other.isLayer &&
        theme == other.theme &&
        painter == other.painter &&
        fiber == other.fiber &&
        paintChildren == other.paintChildren &&
        hitTestable == other.hitTestable;
  }

  @override
  int get hashCode => Object.hash(
    size,
    offset,
    Object.hashAll(children ?? const []),
    data,
    transform,
    opacity,
    isLayer,
    theme,
    painter,
    fiber,
    paintChildren,
    hitTestable,
  );

  @override
  String toString() =>
      'Layout(size: $size, offset: $offset, '
      'children: ${children?.length ?? 0})';

  Layout copyWith({
    ui.Size? size,
    ui.Offset? offset,
    List<Layout>? children,
    LayoutData? data,
    ui.Path? shape,
    Matrix4? transform,
    double? opacity,
    bool? isLayer,
    ThemeData? theme,
    Painter? painter,
    IFiber? fiber,
    bool? paintChildren,
    bool? hitTestable,
  }) {
    return Layout(
      size: size ?? this.size,
      offset: offset ?? this.offset,
      children: children ?? this.children,
      data: data ?? this.data,
      shape: shape ?? this.shape,
      transform: transform ?? this.transform,
      opacity: opacity ?? this.opacity,
      isLayer: isLayer ?? this.isLayer,
      theme: theme ?? this.theme,
      painter: painter ?? this.painter,
      fiber: fiber ?? this.fiber,
      paintChildren: paintChildren ?? this.paintChildren,
      hitTestable: hitTestable ?? this.hitTestable,
    );
  }
}

const _defaultFont = String.fromEnvironment(
  'DEFAULT_FONT_FAMILY',
  defaultValue: 'Arial',
);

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

  /// Sensible defaults for text styling that automatically adapt to themes.
  factory TextStyle.fallback() => const TextStyle(
    color: ThemeColor.onBackground,
    fontSize: 14.0,
    fontWeight: ui.FontWeight.w400,
    fontFamily: _defaultFont,
  );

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

  @override
  String toString() =>
      'TextStyle(color: $color, fontSize: $fontSize, '
      'fontWeight: $fontWeight, fontFamily: $fontFamily)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TextStyle &&
          color == other.color &&
          fontFamily == other.fontFamily &&
          fontSize == other.fontSize &&
          fontWeight == other.fontWeight &&
          fontStyle == other.fontStyle &&
          height == other.height &&
          letterSpacing == other.letterSpacing;

  @override
  int get hashCode => Object.hash(
    color,
    fontFamily,
    fontSize,
    fontWeight,
    fontStyle,
    height,
    letterSpacing,
  );
}

/// Extension to convert [TextStyle] to `dart:ui` types.
extension TextStyleUiExt on TextStyle {
  /// Converts this style to a [ui.TextStyle] for use with
  /// [ui.ParagraphBuilder].
  ui.TextStyle toTextStyle({ui.Color? color}) {
    return ui.TextStyle(
      color: color ?? this.color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      fontStyle: fontStyle,
      fontFamily: fontFamily ?? _defaultFont,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  /// Converts this style to a [ui.ParagraphStyle] for use with
  /// [ui.ParagraphBuilder].
  ui.ParagraphStyle toParagraphStyle({int? maxLines}) {
    return ui.ParagraphStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      fontStyle: fontStyle,
      fontFamily: fontFamily ?? _defaultFont,
      height: height,
      maxLines: maxLines,
    );
  }
}

/// A set of colors for a theme.
class ColorScheme {
  final ui.Color primary;
  final ui.Color onPrimary;
  final ui.Color secondary;
  final ui.Color onSecondary;
  final ui.Color accent;
  final ui.Color onAccent;
  final ui.Color background;
  final ui.Color onBackground;
  final ui.Color surface;
  final ui.Color onSurface;
  final ui.Color error;
  final ui.Color onError;

  const ColorScheme({
    required this.primary,
    required this.onPrimary,
    required this.secondary,
    required this.onSecondary,
    required this.accent,
    required this.onAccent,
    required this.background,
    required this.onBackground,
    required this.surface,
    required this.onSurface,
    required this.error,
    required this.onError,
  });

  factory ColorScheme.light() => const ColorScheme(
    primary: ui.Color(0xFF5E6AD2),
    onPrimary: ui.Color(0xFFF2EAE1),
    secondary: ui.Color(0xFF5E6AD2),
    onSecondary: ui.Color(0xFFFFFFFF),
    accent: ui.Color(0xFF5E6AD2),
    onAccent: ui.Color(0xFFFFFFFF),
    background: ui.Color(0xFFF2EAE1),
    onBackground: ui.Color(0xFF1A1A1A),
    surface: ui.Color(0xFFF2EAE1),
    onSurface: ui.Color(0xFF1A1A1A),
    error: ui.Color(0xFFBA1A1A),
    onError: ui.Color(0xFFFFFFFF),
  );

  factory ColorScheme.dark() => const ColorScheme(
    primary: ui.Color(0xFF262220),
    onPrimary: ui.Color(0xFFF5F2ED),
    secondary: ui.Color(0xFFFF6B3D),
    onSecondary: ui.Color(0xFFFFFFFF),
    accent: ui.Color(0xFFFF6B3D),
    onAccent: ui.Color(0xFFFFFFFF),
    background: ui.Color(0xFF1C1917),
    onBackground: ui.Color(0xFFF5F2ED),
    surface: ui.Color(0xFF262220),
    onSurface: ui.Color(0xFFF5F2ED),
    error: ui.Color(0xFFFFB4AB),
    onError: ui.Color(0xFF690005),
  );

  @override
  String toString() =>
      'ColorScheme(primary: $primary, '
      'secondary: $secondary, background: $background)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ColorScheme &&
          primary == other.primary &&
          onPrimary == other.onPrimary &&
          secondary == other.secondary &&
          onSecondary == other.onSecondary &&
          accent == other.accent &&
          onAccent == other.onAccent &&
          background == other.background &&
          onBackground == other.onBackground &&
          surface == other.surface &&
          onSurface == other.onSurface &&
          error == other.error &&
          onError == other.onError;

  @override
  int get hashCode => Object.hash(
    primary,
    onPrimary,
    secondary,
    onSecondary,
    accent,
    onAccent,
    background,
    onBackground,
    surface,
    onSurface,
    error,
    onError,
  );
}

enum ThemeColorToken {
  primary,
  onPrimary,
  secondary,
  onSecondary,
  accent,
  onAccent,
  background,
  onBackground,
  surface,
  onSurface,
  error,
  onError,
}

/// A color that represents a symbolic token from the theme.
class ThemeColor extends ui.Color {
  final ThemeColorToken token;

  const ThemeColor(this.token) : super(0);

  static const primary = ThemeColor(ThemeColorToken.primary);
  static const onPrimary = ThemeColor(ThemeColorToken.onPrimary);
  static const secondary = ThemeColor(ThemeColorToken.secondary);
  static const onSecondary = ThemeColor(ThemeColorToken.onSecondary);
  static const accent = ThemeColor(ThemeColorToken.accent);
  static const onAccent = ThemeColor(ThemeColorToken.onAccent);
  static const background = ThemeColor(ThemeColorToken.background);
  static const onBackground = ThemeColor(ThemeColorToken.onBackground);
  static const surface = ThemeColor(ThemeColorToken.surface);
  static const onSurface = ThemeColor(ThemeColorToken.onSurface);
  static const error = ThemeColor(ThemeColorToken.error);
  static const onError = ThemeColor(ThemeColorToken.onError);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is ThemeColor && token == other.token;

  @override
  int get hashCode => token.hashCode;
}

/// A set of typographic styles for a theme.
class TextTheme {
  final TextStyle displayLarge;
  final TextStyle displayMedium;
  final TextStyle displaySmall;
  final TextStyle headlineLarge;
  final TextStyle headlineMedium;
  final TextStyle headlineSmall;
  final TextStyle titleLarge;
  final TextStyle titleMedium;
  final TextStyle titleSmall;
  final TextStyle bodyLarge;
  final TextStyle bodyMedium;
  final TextStyle bodySmall;
  final TextStyle labelLarge;
  final TextStyle labelMedium;
  final TextStyle labelSmall;

  const TextTheme({
    required this.displayLarge,
    required this.displayMedium,
    required this.displaySmall,
    required this.headlineLarge,
    required this.headlineMedium,
    required this.headlineSmall,
    required this.titleLarge,
    required this.titleMedium,
    required this.titleSmall,
    required this.bodyLarge,
    required this.bodyMedium,
    required this.bodySmall,
    required this.labelLarge,
    required this.labelMedium,
    required this.labelSmall,
  });

  factory TextTheme.fallback({ui.Color? color}) {
    const fallbackFont = String.fromEnvironment(
      'DEFAULT_FONT_FAMILY',
      defaultValue: 'Arial',
    );
    final effectiveColor = color ?? ThemeColor.onBackground;
    return TextTheme(
      displayLarge: TextStyle(
        color: effectiveColor,
        fontSize: 57,
        fontWeight: ui.FontWeight.w800,
        fontFamily: fallbackFont,
      ),
      displayMedium: TextStyle(
        color: effectiveColor,
        fontSize: 45,
        fontWeight: ui.FontWeight.w800,
        fontFamily: fallbackFont,
      ),
      displaySmall: TextStyle(
        color: effectiveColor,
        fontSize: 36,
        fontWeight: ui.FontWeight.w800,
        fontFamily: fallbackFont,
      ),
      headlineLarge: TextStyle(
        color: effectiveColor,
        fontSize: 32,
        fontWeight: ui.FontWeight.w700,
        fontFamily: fallbackFont,
      ),
      headlineMedium: TextStyle(
        color: effectiveColor,
        fontSize: 28,
        fontWeight: ui.FontWeight.w700,
        fontFamily: fallbackFont,
      ),
      headlineSmall: TextStyle(
        color: effectiveColor,
        fontSize: 24,
        fontWeight: ui.FontWeight.w700,
        fontFamily: fallbackFont,
      ),
      titleLarge: TextStyle(
        color: effectiveColor,
        fontSize: 22,
        fontWeight: ui.FontWeight.w600,
        fontFamily: fallbackFont,
      ),
      titleMedium: TextStyle(
        color: effectiveColor,
        fontSize: 16,
        fontWeight: ui.FontWeight.w600,
        fontFamily: fallbackFont,
      ),
      titleSmall: TextStyle(
        color: effectiveColor,
        fontSize: 14,
        fontWeight: ui.FontWeight.w600,
        fontFamily: fallbackFont,
      ),
      bodyLarge: TextStyle(
        color: effectiveColor,
        fontSize: 16,
        fontWeight: ui.FontWeight.w400,
        fontFamily: fallbackFont,
      ),
      bodyMedium: TextStyle(
        color: effectiveColor,
        fontSize: 14,
        fontWeight: ui.FontWeight.w400,
        fontFamily: fallbackFont,
      ),
      bodySmall: TextStyle(
        color: effectiveColor,
        fontSize: 12,
        fontWeight: ui.FontWeight.w400,
        fontFamily: fallbackFont,
      ),
      labelLarge: TextStyle(
        color: effectiveColor,
        fontSize: 14,
        fontWeight: ui.FontWeight.w500,
        fontFamily: fallbackFont,
      ),
      labelMedium: TextStyle(
        color: effectiveColor,
        fontSize: 12,
        fontWeight: ui.FontWeight.w500,
        fontFamily: fallbackFont,
      ),
      labelSmall: TextStyle(
        color: effectiveColor,
        fontSize: 11,
        fontWeight: ui.FontWeight.w500,
        fontFamily: fallbackFont,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TextTheme &&
          displayLarge == other.displayLarge &&
          displayMedium == other.displayMedium &&
          displaySmall == other.displaySmall &&
          headlineLarge == other.headlineLarge &&
          headlineMedium == other.headlineMedium &&
          headlineSmall == other.headlineSmall &&
          titleLarge == other.titleLarge &&
          titleMedium == other.titleMedium &&
          titleSmall == other.titleSmall &&
          bodyLarge == other.bodyLarge &&
          bodyMedium == other.bodyMedium &&
          bodySmall == other.bodySmall &&
          labelLarge == other.labelLarge &&
          labelMedium == other.labelMedium &&
          labelSmall == other.labelSmall;

  @override
  int get hashCode => Object.hashAll([
    displayLarge,
    displayMedium,
    displaySmall,
    headlineLarge,
    headlineMedium,
    headlineSmall,
    titleLarge,
    titleMedium,
    titleSmall,
    bodyLarge,
    bodyMedium,
    bodySmall,
    labelLarge,
    labelMedium,
    labelSmall,
  ]);
}

/// A centralized container for UI styling information.
class ThemeData {
  final ColorScheme colors;
  final TextTheme textTheme;

  const ThemeData({required this.colors, required this.textTheme});

  factory ThemeData.light() =>
      ThemeData(colors: ColorScheme.light(), textTheme: TextTheme.fallback());

  factory ThemeData.dark() =>
      ThemeData(colors: ColorScheme.dark(), textTheme: TextTheme.fallback());

  /// Resolves a color that might be a [ThemeColor] token.
  ui.Color resolve(ui.Color? color) {
    if (color is ThemeColor) {
      switch (color.token) {
        case ThemeColorToken.primary:
          return colors.primary;
        case ThemeColorToken.onPrimary:
          return colors.onPrimary;
        case ThemeColorToken.secondary:
          return colors.secondary;
        case ThemeColorToken.onSecondary:
          return colors.onSecondary;
        case ThemeColorToken.accent:
          return colors.accent;
        case ThemeColorToken.onAccent:
          return colors.onAccent;
        case ThemeColorToken.background:
          return colors.background;
        case ThemeColorToken.onBackground:
          return colors.onBackground;
        case ThemeColorToken.surface:
          return colors.surface;
        case ThemeColorToken.onSurface:
          return colors.onSurface;
        case ThemeColorToken.error:
          return colors.error;
        case ThemeColorToken.onError:
          return colors.onError;
      }
    }
    if (color == null || color.toARGB32() == 0) return colors.onBackground;
    return color;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ThemeData &&
          colors == other.colors &&
          textTheme == other.textTheme;

  @override
  int get hashCode => Object.hash(colors, textTheme);
}

/// The context used to provide [ThemeData] down the tree.
final themeContext = createContext<ThemeData>(
  ThemeData(colors: ColorScheme.dark(), textTheme: TextTheme.fallback()),
  'ThemeContext',
);

/// The context used to provide a default [TextStyle] for a subtree.
final defaultTextStyleContext = createContext<TextStyle>(
  TextStyle.fallback(),
  'DefaultTextStyleContext',
);

/// The context used to provide an accumulated opacity value down the tree.
final opacityContext = createContext<double>(1.0, 'OpacityContext');

/// Metadata about a component's position among its siblings inside a container
/// (like a Row, Column, or Stack).
class SiblingMetadata {
  /// The index of this child in the parent's sibling collection.
  final int index;

  /// The list of all direct sibling components in the parent collection.
  final List<Component> siblings;

  const SiblingMetadata({required this.index, required this.siblings});

  /// The 1-based position of this child.
  int get position => index + 1;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SiblingMetadata &&
        other.index == index &&
        _listEquals(siblings, other.siblings);
  }

  @override
  int get hashCode => Object.hash(index, Object.hashAll(siblings));

  static bool _listEquals<T>(List<T> a, List<T> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// The context used to pass sibling metadata down the component tree.
final siblingMetadataContext = createContext<SiblingMetadata?>(
  null,
  'SiblingMetadataContext',
);
