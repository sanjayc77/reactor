import 'dart:ui';
import 'package:reactor_ui/reactor_ui.dart';

/// A styling layout/paint decoration configuration.
///
/// [Style] is the primary unit of visual declaration in reactor_ui's
/// stylesheet system. It holds all container layout and paint properties
/// as plain const-friendly fields.
///
/// Styles are designed for two primary use cases:
///   1. **Stylesheet declarations** — `const Style(...)` in stylesheet maps
///   2. **Merging** — `Style.merge()` composes multiple styles with
///      last-write-wins semantics for each field
///
/// Example:
/// ```dart
/// const style = Style(
///   background: Color(0xFF2196F3),
///   padding: EdgeInsets.all(16),
///   borderRadius: 8.0,
/// );
/// ```
class Style {
  final BoxConstraints? constraints;
  final EdgeInsets? padding;
  final Color? background;
  final Border? border;
  final double? borderRadius;
  final List<BoxShadow>? boxShadow;
  final TextStyle? textStyle;
  final Alignment? align;
  final double? width;
  final double? height;

  const Style({
    this.constraints,
    this.padding,
    this.background,
    this.border,
    this.borderRadius,
    this.boxShadow,
    this.textStyle,
    this.align,
    this.width,
    this.height,
  });

  /// Whether this style has no properties set.
  bool get isEmpty =>
      constraints == null &&
      padding == null &&
      background == null &&
      border == null &&
      borderRadius == null &&
      boxShadow == null &&
      textStyle == null &&
      align == null &&
      width == null &&
      height == null;

  /// Resolves [width] and [height] convenience fields into
  /// [BoxConstraints], merging with any explicit [constraints].
  ///
  /// Returns null if neither [width], [height], nor [constraints]
  /// are set.
  BoxConstraints? get resolvedConstraints {
    if (width == null && height == null) return constraints;
    return BoxConstraints(
      minWidth: width ?? constraints?.minWidth ?? 0.0,
      maxWidth: width ?? constraints?.maxWidth ?? double.infinity,
      minHeight: height ?? constraints?.minHeight ?? 0.0,
      maxHeight: height ?? constraints?.maxHeight ?? double.infinity,
    );
  }

  /// Merges this style with [other], with [other] taking precedence
  /// for any non-null field (last-write-wins).
  Style merge(Style other) {
    if (identical(this, other)) return this;
    if (other.isEmpty) return this;
    if (isEmpty) return other;
    return Style(
      constraints: other.constraints ?? constraints,
      padding: other.padding ?? padding,
      background: other.background ?? background,
      border: other.border ?? border,
      borderRadius: other.borderRadius ?? borderRadius,
      boxShadow: other.boxShadow ?? boxShadow,
      textStyle: other.textStyle ?? textStyle,
      align: other.align ?? align,
      width: other.width ?? width,
      height: other.height ?? height,
    );
  }

  /// Combines two Style objects. Equivalent to `merge(other)`.
  Style operator +(Style other) => merge(other);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Style) return false;
    return other.padding == padding &&
        other.background == background &&
        other.align == align &&
        other.borderRadius == borderRadius &&
        other.border == border &&
        other.textStyle == textStyle &&
        other.constraints == constraints &&
        other.width == width &&
        other.height == height &&
        _listEquals(other.boxShadow, boxShadow);
  }

  @override
  int get hashCode => Object.hash(
    padding,
    background,
    align,
    borderRadius,
    border,
    textStyle,
    constraints,
    width,
    height,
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
