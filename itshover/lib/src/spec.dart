import 'dart:typed_data';
import 'package:reactor_ui/reactor_ui.dart';

enum ElementType {
  path,
  circle,
  rect,
  group,
  clipPath,
  defs,
  ellipse,
  text,
}

abstract class ElementSpec<K> {
  final K id;
  final ElementType type;
  final String? className;
  final String? transformOrigin;
  final double? originX;
  final double? originY;
  final K? clipPath;

  const ElementSpec({
    required this.id,
    required this.type,
    this.className,
    this.transformOrigin,
    this.originX,
    this.originY,
    this.clipPath,
  });
}

class GroupSpec<K> extends ElementSpec<K> {
  final List<ElementSpec<K>> children;

  const GroupSpec({
    required super.id,
    ElementType type = ElementType.group,
    super.className,
    super.transformOrigin,
    super.originX,
    super.originY,
    super.clipPath,
    required this.children,
  }) : super(type: type);
}

class LeafElementSpec<K> extends ElementSpec<K> {
  final Uint8List bytecode;

  const LeafElementSpec({
    required super.id,
    required super.type,
    super.className,
    super.transformOrigin,
    super.originX,
    super.originY,
    super.clipPath,
    required this.bytecode,
  });
}

class AnimatedIconSpec<K> {
  final String name;
  final String viewBox;
  final List<ElementSpec<K>> elements;
  final TimelineSpec<K> startTimeline;
  final TimelineSpec<K> stopTimeline;
  final bool looping;

  const AnimatedIconSpec({
    required this.name,
    required this.viewBox,
    required this.elements,
    required this.startTimeline,
    required this.stopTimeline,
    this.looping = false,
  });
}

final _elementLookupCache = Expando<Map<dynamic, ElementSpec<dynamic>>>();

extension AnimatedIconSpecLookup<K> on AnimatedIconSpec<K> {
  ElementSpec<K>? findElement(K id) {
    var map = _elementLookupCache[this];
    if (map == null) {
      map = <dynamic, ElementSpec<dynamic>>{};
      void traverse(ElementSpec<K> el) {
        map![el.id] = el;
        if (el is GroupSpec<K>) {
          for (final child in el.children) {
            traverse(child);
          }
        }
      }

      for (final el in elements) {
        traverse(el);
      }
      _elementLookupCache[this] = map;
    }
    return map[id] as ElementSpec<K>?;
  }
}
