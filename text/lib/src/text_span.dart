import 'package:reactor_ui/reactor_ui.dart';

/// A node in a tree of text spans designed for the Pretext engine.
class TextSpan {
  final String? text;
  final TextStyle? style;
  final List<TextSpan>? children;
  final bool atomic;

  const TextSpan({
    this.text,
    this.style,
    this.children,
    this.atomic = false,
  });

  int get textLength {
    int len = text?.length ?? 0;
    if (children != null) {
      for (final child in children!) {
        len += child.textLength;
      }
    }
    return len;
  }

  List<TextFragment> flatten(TextStyle parentStyle) {
    final List<TextFragment> fragments = [];
    _flatten(this, parentStyle, fragments, atomic);
    return fragments;
  }

  void _flatten(TextSpan span, TextStyle parentStyle,
      List<TextFragment> fragments, bool parentAtomic) {
    final style = parentStyle.merge(span.style);
    final currentAtomic = parentAtomic || span.atomic;

    if (span.text != null && span.text!.isNotEmpty) {
      fragments.add(TextFragment(span.text!, style, currentAtomic));
    }

    if (span.children != null) {
      for (final child in span.children!) {
        _flatten(child, style, fragments, currentAtomic);
      }
    }
  }

  List<SerializedTextFragment> flattenSerialized(
    TextStyle parentStyle,
    List<TextStyle> styleRegistry,
  ) {
    final List<SerializedTextFragment> fragments = [];
    _flattenSerialized(this, parentStyle, styleRegistry, fragments, atomic);
    return fragments;
  }

  void _flattenSerialized(
    TextSpan span,
    TextStyle parentStyle,
    List<TextStyle> styleRegistry,
    List<SerializedTextFragment> fragments,
    bool parentAtomic,
  ) {
    final style = parentStyle.merge(span.style);
    final currentAtomic = parentAtomic || span.atomic;

    if (span.text != null && span.text!.isNotEmpty) {
      var styleId = styleRegistry.indexOf(style);
      if (styleId == -1) {
        styleRegistry.add(style);
        styleId = styleRegistry.length - 1;
      }
      fragments.add(SerializedTextFragment(span.text!, styleId, currentAtomic));
    }

    if (span.children != null) {
      for (final child in span.children!) {
        _flattenSerialized(
            child, style, styleRegistry, fragments, currentAtomic);
      }
    }
  }
}

class TextFragment {
  final String text;
  final TextStyle style;
  final bool atomic;

  TextFragment(this.text, this.style, this.atomic);
}

class SerializedTextFragment {
  final String text;
  final int styleId;
  final bool atomic;

  SerializedTextFragment(this.text, this.styleId, this.atomic);
}
