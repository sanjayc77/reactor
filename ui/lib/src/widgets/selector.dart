import 'package:reactor_core/reactor_core.dart';
import 'package:reactor_ui/reactor_ui.dart'
    show SiblingMetadata, siblingMetadataContext;
import 'widget.dart';

/// Pre-resolved context for style matching, computed once per resolution pass.
///
/// Eliminates redundant [getOwnerWidget] parent walks by caching the widget
/// fiber, component, key string, and classes list.
class MatchContext {
  /// The resolved widget fiber that owns the styled component.
  final IFiber widgetFiber;

  /// The component on the widget fiber.
  final Component widget;

  /// The widget's key as a string, or null.
  final String? id;

  /// The styling classes from the widget, or null.
  final List<Object>? classes;

  MatchContext(this.widgetFiber, this.widget, this.id, this.classes);

  /// Constructs a [MatchContext] by walking up from the given [fiber] to find
  /// the owning widget.
  factory MatchContext.resolve(IFiber fiber, List<Object>? styledClasses) {
    final widgetFiber = getOwnerWidget(fiber);
    final widget = widgetFiber.component;
    return MatchContext(
      widgetFiber,
      widget,
      widget.key?.toString(),
      styledClasses,
    );
  }
}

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
abstract class Selector<E> {
  const Selector();

  /// Checks if this selector matches the given [fiber].
  bool matches(IFiber fiber);

  /// Checks if this selector matches using a pre-resolved [MatchContext].
  ///
  /// This avoids redundant [getOwnerWidget] parent walks. The default
  /// implementation delegates to [matches] for backward compatibility.
  bool matchesCtx(IFiber fiber, MatchContext ctx) => matches(fiber);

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
  static Selector<E> selector<E>(Selector<E> s) => s;
  static Selector<Never> id(String id) => IdSelector(id);
  static Selector<Never> widget<T extends Component>() => WidgetSelector<T>();
  static Selector<Never> nth(bool Function(int position) predicate) =>
      NthSelector(predicate);
  static Selector<Never> nthOfType<T extends Component>(
    bool Function(int position) predicate,
  ) => NthSelector(predicate, widgetType: T);
  static Selector<E> any<E>(List<Selector<dynamic>> selectors) =>
      OrSelector<E>(selectors);
  static Selector<E> all<E>(List<Selector<dynamic>> selectors) =>
      AndSelector<E>(selectors);

  // Logical combinators via operator overloading
  Selector<E> operator |(Selector<dynamic> other) =>
      OrSelector<E>([this, other]);
  Selector<E> operator &(Selector<dynamic> other) =>
      AndSelector<E>([this, other]);

  // Relationship combinators
  Selector<E> operator >(Selector<dynamic> child) =>
      ChildSelector<E>(this, child);
  Selector<E> operator >>(Selector<dynamic> descendant) =>
      DescendantSelector<E>(this, descendant);
  Selector<E> operator +(Selector<dynamic> nextSibling) =>
      AdjacentSiblingSelector<E>(this, nextSibling);
}

/// Matches elements by their unique local or global key ID.
class IdSelector extends Selector<Never> {
  final String id;
  const IdSelector(this.id);

  @override
  bool matches(IFiber fiber) {
    final widgetFiber = getOwnerWidget(fiber);
    final key = widgetFiber.component.key;
    return key?.toString() == id;
  }

  @override
  bool matchesCtx(IFiber fiber, MatchContext ctx) => ctx.id == id;

  @override
  Specificity get specificity => const Specificity(1, 0, 0);

  @override
  String? get primaryId => id;

  @override
  bool operator ==(Object other) => other is IdSelector && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// A const-constructable token that identifies a styling class or
/// pseudo-state.
///
/// [StyleClass] is the primary unit for naming reusable style classes in a
/// [StyleSheet]. As a [Selector], it matches any widget whose
/// [Widget.classes] list contains this exact token (by value equality).
///
/// Both [token] and [pseudo] accept any `const` object — a [String], an
/// enum value, a library constant such as [Alignment.topLeft], or any other
/// constant — making it easy to reuse existing domain types without parallel
/// string declarations.
///
/// **Performance note:** Always declare [StyleClass] tokens as top-level
/// `const` values. This makes them VM singletons and enables O(1) identity
/// comparison (`identical`) during style matching.
///
/// Example:
/// ```dart
/// const btn        = StyleClass('btn');
/// const btnHovered = StyleClass('btn', pseudo: 'hovered');
///
/// // Wrapping an existing domain enum as a token:
/// const networkLoading = StyleClass(NetworkState.loading);
///
/// // Domain enum as the pseudo-state discriminant:
/// const boxHovered = StyleClass('box', pseudo: BoxState.hovered);
///
/// // Wrapping an existing library constant:
/// const classAlignCenter = StyleClass(Alignment.center);
/// ```
class StyleClass extends Selector<Never> {
  /// The primary token identifying this class. May be any `const` object:
  /// a [String], an enum value, or any other constant.
  final Object token;

  /// An optional secondary discriminant representing a conditional state.
  /// May be any `const` object: a [String], an enum value, etc.
  final Object? pseudo;

  const StyleClass(this.token, {this.pseudo});

  @override
  bool matches(IFiber fiber) {
    final widgetFiber = getOwnerWidget(fiber);
    final component = widgetFiber.component;
    if (component is Widget) {
      return component.classes?.contains(this) ?? false;
    }
    return false;
  }

  @override
  bool matchesCtx(IFiber fiber, MatchContext ctx) =>
      ctx.classes?.contains(this) ?? false;

  @override
  Specificity get specificity => const Specificity(0, 1, 0);

  /// Returns `[this]` so the stylesheet index is keyed on the [StyleClass]
  /// object itself, enabling O(1) lookup via [StyleClass.hashCode].
  @override
  Iterable<Object>? get primaryClasses => [this];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StyleClass && other.token == token && other.pseudo == pseudo);

  @override
  int get hashCode => Object.hash(token, pseudo);

  @override
  String toString() => pseudo != null ? '$token:$pseudo' : '$token';
}

/// Matches components based on their concrete runtime type.
class WidgetSelector<T extends Component> extends Selector<Never> {
  const WidgetSelector();

  @override
  bool matches(IFiber fiber) {
    final widgetFiber = getOwnerWidget(fiber);
    return widgetFiber.component is T;
  }

  @override
  bool matchesCtx(IFiber fiber, MatchContext ctx) => ctx.widget is T;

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
class NthSelector extends Selector<Never> {
  final bool Function(int position) predicate;
  final Type? widgetType;

  const NthSelector(this.predicate, {this.widgetType});

  @override
  bool matches(IFiber fiber) {
    final widgetFiber = getOwnerWidget(fiber);
    return _matchesWidget(widgetFiber);
  }

  @override
  bool matchesCtx(IFiber fiber, MatchContext ctx) {
    return _matchesWidget(ctx.widgetFiber);
  }

  bool _matchesWidget(IFiber widgetFiber) {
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
class OrSelector<E> extends Selector<E> {
  final List<Selector<dynamic>> selectors;
  const OrSelector(this.selectors);

  @override
  bool matches(IFiber fiber) => selectors.any((s) => s.matches(fiber));

  @override
  bool matchesCtx(IFiber fiber, MatchContext ctx) =>
      selectors.any((s) => s.matchesCtx(fiber, ctx));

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
    if (other is! OrSelector<E>) return false;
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
class AndSelector<E> extends Selector<E> {
  final List<Selector<dynamic>> selectors;
  const AndSelector(this.selectors);

  @override
  bool matches(IFiber fiber) => selectors.every((s) => s.matches(fiber));

  @override
  bool matchesCtx(IFiber fiber, MatchContext ctx) =>
      selectors.every((s) => s.matchesCtx(fiber, ctx));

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
    if (other is! AndSelector<E>) return false;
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

/// Abstract base class for selectors representing relationships between a
/// context selector and a subject selector.
abstract class RelationshipSelector<E> extends Selector<E> {
  final Selector<E> contextSelector;
  final Selector<dynamic> subjectSelector;

  const RelationshipSelector(this.contextSelector, this.subjectSelector);

  @override
  Specificity get specificity =>
      contextSelector.specificity + subjectSelector.specificity;

  @override
  String? get primaryId => subjectSelector.primaryId;

  @override
  Iterable<Object>? get primaryClasses => subjectSelector.primaryClasses;

  @override
  Iterable<Type>? get primaryTypes => subjectSelector.primaryTypes;

  @override
  bool get isComplex => true;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other.runtimeType == runtimeType &&
          other is RelationshipSelector<E> &&
          other.contextSelector == contextSelector &&
          other.subjectSelector == subjectSelector;

  @override
  int get hashCode => Object.hash(contextSelector, subjectSelector);
}

/// Matches if the element matches the child selector and its direct parent
/// matches the parent selector.
class ChildSelector<E> extends RelationshipSelector<E> {
  const ChildSelector(super.contextSelector, super.subjectSelector);

  @override
  bool matches(IFiber fiber) {
    final widgetFiber = getOwnerWidget(fiber);
    if (!subjectSelector.matches(widgetFiber)) return false;
    final parent = _getLogicalParent(widgetFiber);
    if (parent == null) return false;
    return contextSelector.matches(parent);
  }

  @override
  bool matchesCtx(IFiber fiber, MatchContext ctx) {
    if (!subjectSelector.matchesCtx(ctx.widgetFiber, ctx)) return false;
    final parent = _getLogicalParent(ctx.widgetFiber);
    if (parent == null) return false;
    return contextSelector.matches(parent);
  }
}

/// Matches if the element matches the descendant selector and some ancestor
/// matches the ancestor selector.
class DescendantSelector<E> extends RelationshipSelector<E> {
  const DescendantSelector(super.contextSelector, super.subjectSelector);

  @override
  bool matches(IFiber fiber) {
    final widgetFiber = getOwnerWidget(fiber);
    if (!subjectSelector.matches(widgetFiber)) return false;
    var ancestor = _getLogicalParent(widgetFiber);
    while (ancestor != null) {
      if (contextSelector.matches(ancestor)) return true;
      ancestor = _getLogicalParent(ancestor);
    }
    return false;
  }

  @override
  bool matchesCtx(IFiber fiber, MatchContext ctx) {
    if (!subjectSelector.matchesCtx(ctx.widgetFiber, ctx)) return false;
    var ancestor = _getLogicalParent(ctx.widgetFiber);
    while (ancestor != null) {
      if (contextSelector.matches(ancestor)) return true;
      ancestor = _getLogicalParent(ancestor);
    }
    return false;
  }
}

/// Matches if the element matches the next selector and the immediate
/// preceding sibling matches the previous selector.
class AdjacentSiblingSelector<E> extends RelationshipSelector<E> {
  const AdjacentSiblingSelector(super.contextSelector, super.subjectSelector);

  @override
  bool matches(IFiber fiber) {
    final widgetFiber = getOwnerWidget(fiber);
    if (!subjectSelector.matches(widgetFiber)) return false;
    final prevSiblingFiber = _getPreviousSiblingFiber(widgetFiber);
    if (prevSiblingFiber == null) return false;
    return contextSelector.matches(prevSiblingFiber);
  }

  @override
  bool matchesCtx(IFiber fiber, MatchContext ctx) {
    if (!subjectSelector.matchesCtx(ctx.widgetFiber, ctx)) return false;
    final prevSiblingFiber = _getPreviousSiblingFiber(ctx.widgetFiber);
    if (prevSiblingFiber == null) return false;
    return contextSelector.matches(prevSiblingFiber);
  }
}
