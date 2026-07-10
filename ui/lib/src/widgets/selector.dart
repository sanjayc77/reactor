import 'package:reactor_core/reactor_core.dart';
import 'package:reactor_ui/reactor_ui.dart'
    show SiblingMetadata, siblingMetadataContext;
import 'widget.dart';

/// Helper to walk UP and find the Widget that owns the Styled component.
IFiber getOwnerWidget(IFiber fiber) {
  var cur = fiber;
  while (cur.component is! Widget) {
    final parent = (cur as Fiber).parent;
    if (parent == null) break;
    cur = parent;
  }
  return cur;
}

/// Helper to walk DOWN and find the Widget child under a wrapper/provider.
IFiber _getWidgetChild(IFiber fiber) {
  var cur = fiber;
  while (cur.component is! Widget && (cur as Fiber).children.isNotEmpty) {
    cur = cur.children.first;
  }
  return cur;
}

/// Helper to walk up the parent chain and find the nearest logical parent
/// Widget.
IFiber? _getLogicalParent(IFiber fiber) {
  var parent = (fiber as Fiber).parent;
  while (parent != null) {
    final comp = parent.component;
    if (comp is Widget) {
      return parent;
    }
    parent = parent.parent;
  }
  return null;
}

/// Helper to find the previous sibling widget's fiber in the active container.
IFiber? _getPreviousSiblingFiber(IFiber widgetFiber) {
  final providerFiber = (widgetFiber as Fiber).parent;
  if (providerFiber == null) return null;
  final containerFiber = providerFiber.parent;
  if (containerFiber == null) return null;

  final index = containerFiber.children.indexOf(providerFiber);
  if (index <= 0) return null;

  final prevProviderFiber = containerFiber.children[index - 1];
  return _getWidgetChild(prevProviderFiber);
}

/// Represents CSS-like specificity.
/// Compared from left-to-right (IDs, Classes/States, Elements).
class Specificity implements Comparable<Specificity> {
  final int ids;
  final int classes;
  final int elements;

  const Specificity(this.ids, this.classes, this.elements);

  const Specificity.zero() : this(0, 0, 0);

  Specificity operator +(Specificity other) => Specificity(
    ids + other.ids,
    classes + other.classes,
    elements + other.elements,
  );

  @override
  int compareTo(Specificity other) {
    if (ids != other.ids) return ids.compareTo(other.ids);
    if (classes != other.classes) return classes.compareTo(other.classes);
    return elements.compareTo(other.elements);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Specificity &&
        other.ids == ids &&
        other.classes == classes &&
        other.elements == elements;
  }

  @override
  int get hashCode => Object.hash(ids, classes, elements);

  @override
  String toString() => '($ids, $classes, $elements)';
}

/// Base class representing a stylesheet query selector.
abstract class Selector {
  const Selector();

  /// Checks if this selector matches the given [fiber].
  bool matches(IFiber fiber);

  /// The specificity weight of this selector.
  Specificity get specificity;

  /// Returns the primary ID target of this selector, if any.
  String? get primaryId => null;

  /// Returns the primary class targets of this selector, if any.
  Iterable<Object>? get primaryClasses => null;

  /// Returns the primary widget type targets of this selector, if any.
  Iterable<Type>? get primaryTypes => null;

  /// Whether this selector represents a complex relationship combinator.
  bool get isComplex => false;

  // Static constructors
  static Selector id(String id) => IdSelector(id);
  static Selector style<T>(T style) => StyleSelector<T>(style);
  static Selector widget<T extends Component>() => WidgetSelector<T>();
  static Selector nth(bool Function(int position) predicate) =>
      NthSelector(predicate);
  static Selector nthOfType<T extends Component>(
    bool Function(int position) predicate,
  ) => NthSelector(predicate, widgetType: T);
  static Selector any(List<Selector> selectors) => OrSelector(selectors);
  static Selector all(List<Selector> selectors) => AndSelector(selectors);

  // Logical combinators via operator overloading
  Selector operator |(Selector other) => OrSelector([this, other]);
  Selector operator &(Selector other) => AndSelector([this, other]);

  // Relationship combinators
  Selector operator >(Selector child) => ChildSelector(this, child);
  Selector operator >>(Selector descendant) =>
      DescendantSelector(this, descendant);
  Selector operator +(Selector nextSibling) =>
      AdjacentSiblingSelector(this, nextSibling);
}

/// Matches elements by their unique local or global key ID.
class IdSelector extends Selector {
  final String id;
  const IdSelector(this.id);

  @override
  bool matches(IFiber fiber) {
    final widgetFiber = getOwnerWidget(fiber);
    final key = widgetFiber.component.key;
    return key?.toString() == id;
  }

  @override
  Specificity get specificity => const Specificity(1, 0, 0);

  @override
  String? get primaryId => id;

  @override
  bool operator ==(Object other) => other is IdSelector && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Matches widgets that define specific styling class/state elements.
class StyleSelector<T> extends Selector {
  final T styleClass;
  const StyleSelector(this.styleClass);

  @override
  bool matches(IFiber fiber) {
    final widgetFiber = getOwnerWidget(fiber);
    final component = widgetFiber.component;
    if (component is Widget) {
      return component.classes?.contains(styleClass) ?? false;
    }
    return false;
  }

  @override
  Specificity get specificity => const Specificity(0, 1, 0);

  @override
  Iterable<Object>? get primaryClasses => [styleClass as Object];

  @override
  bool operator ==(Object other) =>
      other is StyleSelector<T> && other.styleClass == styleClass;

  @override
  int get hashCode => styleClass.hashCode;
}

/// Matches components based on their concrete runtime type.
class WidgetSelector<T extends Component> extends Selector {
  const WidgetSelector();

  @override
  bool matches(IFiber fiber) {
    final widgetFiber = getOwnerWidget(fiber);
    return widgetFiber.component is T;
  }

  @override
  Specificity get specificity => const Specificity(0, 0, 1);

  @override
  Iterable<Type>? get primaryTypes => [T];

  @override
  bool operator ==(Object other) => other is WidgetSelector<T>;

  @override
  int get hashCode => T.hashCode;
}

/// Matches components based on their sibling index positions.
class NthSelector extends Selector {
  final bool Function(int position) predicate;
  final Type? widgetType;

  const NthSelector(this.predicate, {this.widgetType});

  @override
  bool matches(IFiber fiber) {
    final widgetFiber = getOwnerWidget(fiber);
    final metadata =
        (widgetFiber as Fiber).context.values[siblingMetadataContext]?.value
            as SiblingMetadata?;
    if (metadata == null) return false;

    final targetComponent = metadata.siblings[metadata.index];

    final siblings = metadata.siblings.where((child) {
      if (widgetType != null) {
        return child.runtimeType == widgetType;
      }
      return true;
    }).toList();

    final positionIndex = siblings.indexOf(targetComponent);
    if (positionIndex == -1) return false;

    final position = positionIndex + 1;
    return predicate(position);
  }

  @override
  Specificity get specificity => const Specificity(0, 1, 0);

  @override
  Iterable<Type>? get primaryTypes => widgetType != null ? [widgetType!] : null;

  @override
  bool operator ==(Object other) =>
      other is NthSelector &&
      other.predicate == predicate &&
      other.widgetType == widgetType;

  @override
  int get hashCode => Object.hash(predicate, widgetType);
}

/// Matches if any sub-selector matches (Logical OR).
class OrSelector extends Selector {
  final List<Selector> selectors;
  const OrSelector(this.selectors);

  @override
  bool matches(IFiber fiber) => selectors.any((s) => s.matches(fiber));

  @override
  Specificity get specificity {
    if (selectors.isEmpty) return const Specificity.zero();
    var max = selectors.first.specificity;
    for (int i = 1; i < selectors.length; i++) {
      final spec = selectors[i].specificity;
      if (spec.compareTo(max) > 0) {
        max = spec;
      }
    }
    return max;
  }

  @override
  bool get isComplex => selectors.any((s) => s.isComplex);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! OrSelector) return false;
    if (identical(selectors, other.selectors)) return true;
    if (selectors.length != other.selectors.length) return false;
    for (int i = 0; i < selectors.length; i++) {
      if (selectors[i] != other.selectors[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(selectors);
}

/// Matches only if all sub-selectors match (Logical AND).
class AndSelector extends Selector {
  final List<Selector> selectors;
  const AndSelector(this.selectors);

  @override
  bool matches(IFiber fiber) => selectors.every((s) => s.matches(fiber));

  @override
  Specificity get specificity {
    var sum = const Specificity.zero();
    for (final s in selectors) {
      sum = sum + s.specificity;
    }
    return sum;
  }

  @override
  String? get primaryId {
    for (final s in selectors) {
      final id = s.primaryId;
      if (id != null) return id;
    }
    return null;
  }

  @override
  Iterable<Object>? get primaryClasses {
    final list = <Object>[];
    for (final s in selectors) {
      final cls = s.primaryClasses;
      if (cls != null) list.addAll(cls);
    }
    return list.isEmpty ? null : list;
  }

  @override
  Iterable<Type>? get primaryTypes {
    final list = <Type>[];
    for (final s in selectors) {
      final t = s.primaryTypes;
      if (t != null) list.addAll(t);
    }
    return list.isEmpty ? null : list;
  }

  @override
  bool get isComplex => selectors.any((s) => s.isComplex);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! AndSelector) return false;
    if (identical(selectors, other.selectors)) return true;
    if (selectors.length != other.selectors.length) return false;
    for (int i = 0; i < selectors.length; i++) {
      if (selectors[i] != other.selectors[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(selectors);
}

/// Matches if the element matches the child selector and its direct parent
/// matches the parent selector.
class ChildSelector extends Selector {
  final Selector parentSelector;
  final Selector childSelector;

  const ChildSelector(this.parentSelector, this.childSelector);

  @override
  bool matches(IFiber fiber) {
    final widgetFiber = getOwnerWidget(fiber);
    if (!childSelector.matches(widgetFiber)) return false;
    final parent = _getLogicalParent(widgetFiber);
    if (parent == null) return false;
    return parentSelector.matches(parent);
  }

  @override
  Specificity get specificity =>
      parentSelector.specificity + childSelector.specificity;

  @override
  String? get primaryId => childSelector.primaryId;

  @override
  Iterable<Object>? get primaryClasses => childSelector.primaryClasses;

  @override
  Iterable<Type>? get primaryTypes => childSelector.primaryTypes;

  @override
  bool get isComplex => true;

  @override
  bool operator ==(Object other) =>
      other is ChildSelector &&
      other.parentSelector == parentSelector &&
      other.childSelector == childSelector;

  @override
  int get hashCode => Object.hash(parentSelector, childSelector);
}

/// Matches if the element matches the descendant selector and some ancestor
/// matches the ancestor selector.
class DescendantSelector extends Selector {
  final Selector ancestorSelector;
  final Selector descendantSelector;

  const DescendantSelector(this.ancestorSelector, this.descendantSelector);

  @override
  bool matches(IFiber fiber) {
    final widgetFiber = getOwnerWidget(fiber);
    if (!descendantSelector.matches(widgetFiber)) return false;
    var ancestor = _getLogicalParent(widgetFiber);
    while (ancestor != null) {
      if (ancestorSelector.matches(ancestor)) return true;
      ancestor = _getLogicalParent(ancestor);
    }
    return false;
  }

  @override
  Specificity get specificity =>
      ancestorSelector.specificity + descendantSelector.specificity;

  @override
  String? get primaryId => descendantSelector.primaryId;

  @override
  Iterable<Object>? get primaryClasses => descendantSelector.primaryClasses;

  @override
  Iterable<Type>? get primaryTypes => descendantSelector.primaryTypes;

  @override
  bool get isComplex => true;

  @override
  bool operator ==(Object other) =>
      other is DescendantSelector &&
      other.ancestorSelector == ancestorSelector &&
      other.descendantSelector == descendantSelector;

  @override
  int get hashCode => Object.hash(ancestorSelector, descendantSelector);
}

/// Matches if the element matches the next selector and the immediate
/// preceding sibling matches the previous selector.
class AdjacentSiblingSelector extends Selector {
  final Selector previousSelector;
  final Selector nextSelector;

  const AdjacentSiblingSelector(this.previousSelector, this.nextSelector);

  @override
  bool matches(IFiber fiber) {
    final widgetFiber = getOwnerWidget(fiber);
    if (!nextSelector.matches(widgetFiber)) return false;
    final prevSiblingFiber = _getPreviousSiblingFiber(widgetFiber);
    if (prevSiblingFiber == null) return false;
    return previousSelector.matches(prevSiblingFiber);
  }

  @override
  Specificity get specificity =>
      previousSelector.specificity + nextSelector.specificity;

  @override
  String? get primaryId => nextSelector.primaryId;

  @override
  Iterable<Object>? get primaryClasses => nextSelector.primaryClasses;

  @override
  Iterable<Type>? get primaryTypes => nextSelector.primaryTypes;

  @override
  bool get isComplex => true;

  @override
  bool operator ==(Object other) =>
      other is AdjacentSiblingSelector &&
      other.previousSelector == previousSelector &&
      other.nextSelector == nextSelector;

  @override
  int get hashCode => Object.hash(previousSelector, nextSelector);
}
