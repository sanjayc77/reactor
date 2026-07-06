import 'dart:ui';
import 'package:reactor_ui/reactor_ui.dart';

/// Base class representing a decorator or layout wrapper.
abstract class WidgetTag {
  const WidgetTag();

  /// Wraps the [child] component in the styling/layout component(s).
  Component apply(Component child);
}

/// A concrete styling tag holding container properties (fill color, border,
/// border radius, box shadows, padding, constraints, and default text style).
class Tag extends WidgetTag implements MergeableTag<Tag> {
  final BoxConstraints? constraints;
  final EdgeInsets? padding;
  final Color? color;
  final Border? border;
  final double? borderRadius;
  final List<BoxShadow>? boxShadow;
  final TextStyle? textStyle;

  const Tag({
    this.constraints,
    this.padding,
    this.color,
    this.border,
    this.borderRadius,
    this.boxShadow,
    this.textStyle,
  });

  const Tag.constraints(BoxConstraints constraints)
    : this(constraints: constraints);
  const Tag.padding(EdgeInsets padding) : this(padding: padding);
  const Tag.background(Color color) : this(color: color);
  const Tag.border(Border border) : this(border: border);
  const Tag.borderRadius(double radius) : this(borderRadius: radius);
  const Tag.boxShadow(List<BoxShadow> boxShadow) : this(boxShadow: boxShadow);
  const Tag.textStyle(TextStyle textStyle) : this(textStyle: textStyle);

  @override
  Tag merge(Tag other) {
    return Tag(
      constraints: other.constraints ?? constraints,
      padding: other.padding ?? padding,
      color: other.color ?? color,
      border: other.border ?? border,
      borderRadius: other.borderRadius ?? borderRadius,
      boxShadow: other.boxShadow ?? boxShadow,
      textStyle: other.textStyle ?? textStyle,
    );
  }

  @override
  Component apply(Component child) {
    Component result = child;
    if (textStyle != null) {
      result = DefaultTextStyle(style: textStyle!, child: result);
    }
    // Wrap in Box to apply all container visual and layout styles
    return Box(
      constraints: constraints,
      padding: padding,
      color: color,
      border: border,
      borderRadius: borderRadius,
      boxShadow: boxShadow,
      child: result,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Tag) return false;
    return other.constraints == constraints &&
        other.padding == padding &&
        other.color == color &&
        other.border == border &&
        other.borderRadius == borderRadius &&
        other.textStyle == textStyle &&
        _listEquals(other.boxShadow, boxShadow);
  }

  @override
  int get hashCode => Object.hash(
    constraints,
    padding,
    color,
    border,
    borderRadius,
    textStyle,
    boxShadow == null ? null : Object.hashAll(boxShadow!),
  );

  static bool _listEquals(List<Object?>? a, List<Object?>? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// A styling layout/paint decoration configuration.
class Style {
  final Object? id;
  final List<Object> classes;
  final List<WidgetTag> tags;

  const Style({this.id, this.classes = const [], this.tags = const []});

  /// Constructor for a pure ID selector.
  const Style.id(this.id) : classes = const [], tags = const [];

  /// Constructor for pure class selectors.
  const Style.classes(this.classes) : id = null, tags = const [];

  /// Appends an ad-hoc layout/paint tag to this style.
  Style _withTag(WidgetTag tag) =>
      Style(id: id, classes: classes, tags: [...tags, tag]);

  // Fluent modifiers to append tags inline:
  Style padding(EdgeInsets padding) => _withTag(Tag.padding(padding));
  Style background(Color color) => _withTag(Tag.background(color));
  Style align(Alignment alignment) => _withTag(AlignTag(alignment));
  Style borderRadius(double radius) => _withTag(Tag.borderRadius(radius));
  Style border({Color? color, double? width}) => _withTag(
    Tag.border(
      Border.all(color: color ?? const Color(0xFF000000), width: width ?? 1.0),
    ),
  );
  Style textStyle(TextStyle textStyle) => _withTag(Tag.textStyle(textStyle));

  /// Combines two Style objects, merging selectors and tags.
  Style operator +(Style other) => Style(
    id: other.id ?? id,
    classes: [...classes, ...other.classes],
    tags: [...tags, ...other.tags],
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Style) return false;
    return other.id == id &&
        _listEquals(other.classes, classes) &&
        _listEquals(other.tags, tags);
  }

  @override
  int get hashCode =>
      Object.hash(id, Object.hashAll(classes), Object.hashAll(tags));

  static bool _listEquals(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Extension on lists of enums to compile class selectors into a
/// [Style] object.
extension StyleListExtension<T extends Enum> on List<T> {
  /// Compiles a list of enums into a class-selector style.
  Style get styles => Style.classes(this);
}

// --- Non-Box Concrete Widget Tags --------------------------------------------

class AlignTag extends WidgetTag {
  final Alignment alignment;
  const AlignTag(this.alignment);

  @override
  Component apply(Component child) => Align(alignment: alignment, child: child);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AlignTag && other.alignment == alignment;

  @override
  int get hashCode => alignment.hashCode;
}
