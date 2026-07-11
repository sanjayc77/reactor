import 'package:reactor_core/reactor_core.dart';
import 'package:reactor_ui/reactor_ui.dart'
    show Style, WidgetTag, SiblingMetadata, siblingMetadataContext;
import 'selector.dart';

/// The stylesheet context key used to pass the active [StyleSheet] down the
/// component tree.
final styleSheetContext = createContext<StyleSheet?>(null, 'StyleSheetContext');

/// An interface for styling tags that can be merged with other tags of the
/// same type to resolve specificity.
abstract class MergeableTag<T> {
  /// Merges this tag with [other], with [other] taking precedence for non-null
  /// fields.
  T merge(T other);
}

/// An abstract stylesheet containing selectors mapped to [Style]s.
/// An abstract stylesheet containing selectors mapped to [Style]s.
class StyleSheet<E> {
  final Map<Selector<E>, Style> rules;

  // Pre-computed rule indices for fast lookup
  final Map<String, List<MapEntry<Selector<E>, Style>>> _rulesById = {};
  final Map<Object, List<MapEntry<Selector<E>, Style>>> _rulesByClass = {};
  final Map<Type, List<MapEntry<Selector<E>, Style>>> _rulesByType = {};
  final List<MapEntry<Selector<E>, Style>> _otherRules = [];

  // Cache whether this stylesheet contains any complex relationship selectors
  final bool hasComplexRules;

  StyleSheet(this.rules)
    : hasComplexRules = rules.keys.any((s) => s.isComplex) {
    for (final entry in rules.entries) {
      final selector = entry.key;
      bool indexed = false;

      final id = selector.primaryId;
      if (id != null) {
        _rulesById.putIfAbsent(id, () => []).add(entry);
        indexed = true;
      }

      final classes = selector.primaryClasses;
      if (classes != null && classes.isNotEmpty) {
        for (final c in classes) {
          _rulesByClass.putIfAbsent(c, () => []).add(entry);
        }
        indexed = true;
      }

      final types = selector.primaryTypes;
      if (types != null && types.isNotEmpty) {
        for (final t in types) {
          _rulesByType.putIfAbsent(t, () => []).add(entry);
        }
        indexed = true;
      }

      if (!indexed) {
        _otherRules.add(entry);
      }
    }
  }

  /// Checks if there are any complex relationship rules in the stylesheet
  /// that are potentially applicable to a component with the given [type],
  /// [classes], and [id].
  bool hasComplexRulesFor({
    required Type type,
    List<Object>? classes,
    String? id,
  }) {
    if (!hasComplexRules) return false;

    // Check if any complex rules exist in _otherRules (unindexed wildcard/sibling rules)
    if (_otherRules.any((entry) => entry.key.isComplex)) return true;

    // Check _rulesByType
    final typeRules = _rulesByType[type];
    if (typeRules != null && typeRules.any((entry) => entry.key.isComplex)) {
      return true;
    }

    // Check _rulesByClass
    if (classes != null) {
      for (final c in classes) {
        final classRules = _rulesByClass[c];
        if (classRules != null &&
            classRules.any((entry) => entry.key.isComplex)) {
          return true;
        }
      }
    }

    // Check _rulesById
    if (id != null) {
      final idRules = _rulesById[id];
      if (idRules != null && idRules.any((entry) => entry.key.isComplex)) {
        return true;
      }
    }

    return false;
  }
}

/// A wrapper component that queries the stylesheet and wraps its child with the
/// resolved layout and styling tags.
class Styled extends Component {
  final List<Object>? classes;
  final Style? styles;
  final Component child;

  const Styled({super.key, this.classes, this.styles, required this.child});

  @override
  get props => (classes, styles, child);

  @override
  Component? render() {
    final stylesheet = useContext(styleSheetContext);
    final fiber = useFiber();
    final siblingMetadata = useContext(siblingMetadataContext);

    // Resolves and merges matching style tags.
    // If the stylesheet has no complex relationship selectors applicable to
    // this component, we can safely memoize the resolved style tags based on
    // the active stylesheet, classes list, inline styles, and local sibling
    // metadata.
    final widgetFiber = getOwnerWidget(fiber);
    final widget = widgetFiber.component;
    final id = widget.key?.toString();
    final classesHash = useObjectHash(classes);

    final hasComplex = useMemo(
      () =>
          stylesheet != null &&
          stylesheet.hasComplexRulesFor(
            type: widget.runtimeType,
            classes: classes,
            id: id,
          ),
      [stylesheet, classesHash],
    );

    final resolvedTags = useMemo(
      () {
        final resolvedStyle = _resolveStyle(stylesheet, fiber, siblingMetadata);
        return _computeResolvedTags(resolvedStyle);
      },
      [
        stylesheet,
        classesHash,
        styles,
        siblingMetadata,
        if (hasComplex) Object(),
      ],
    );

    if (resolvedTags.isEmpty) return child;

    // Apply resolved styling tags recursively from inside out
    Component result = child;
    for (final tag in resolvedTags.reversed) {
      result = tag.apply(result);
    }
    return result;
  }

  /// Computes the final merged/processed list of widget tags.
  List<WidgetTag> _computeResolvedTags(Style resolvedStyle) {
    if (resolvedStyle.tags.isEmpty) return const [];

    // Group and merge mergeable tags (like Tag) by type to avoid duplicate
    // wrapping.
    final resolvedTags = <WidgetTag>[];
    final mergeableGroups = <Type, List<WidgetTag>>{};

    for (final tag in resolvedStyle.tags) {
      if (tag is MergeableTag) {
        mergeableGroups.putIfAbsent(tag.runtimeType, () => []).add(tag);
      } else {
        resolvedTags.add(tag);
      }
    }

    // Merge each group in specificity order (last one takes precedence)
    for (final entry in mergeableGroups.entries) {
      final group = entry.value;
      if (group.isEmpty) continue;
      var merged = group.first;
      for (int i = 1; i < group.length; i++) {
        merged = (merged as MergeableTag).merge(group[i]) as WidgetTag;
      }
      resolvedTags.add(merged);
    }

    return resolvedTags;
  }

  /// Helper to resolve matched stylesheet rules and merge them with inline
  /// styles.
  Style _resolveStyle(
    StyleSheet<dynamic>? stylesheet,
    IFiber fiber,
    SiblingMetadata? siblingMetadata,
  ) {
    final matchedStyles = <(Selector<dynamic>, Style, int)>[];

    if (stylesheet != null) {
      // Find candidate rules using indices to avoid walking all stylesheet
      // rules.
      final candidates = <MapEntry<Selector<dynamic>, Style>>{};

      final widgetFiber = getOwnerWidget(fiber);
      final widgetKey = widgetFiber.component.key;

      if (widgetKey != null) {
        final idRules = stylesheet._rulesById[widgetKey.toString()];
        if (idRules != null) candidates.addAll(idRules);
      }

      // 2. Match by classes
      if (classes != null) {
        for (final c in classes!) {
          final classRules = stylesheet._rulesByClass[c];
          if (classRules != null) candidates.addAll(classRules);
        }
      }

      // 3. Match by widget type
      final typeRules =
          stylesheet._rulesByType[widgetFiber.component.runtimeType];
      if (typeRules != null) candidates.addAll(typeRules);

      // 4. Always include complex or unindexed rules
      candidates.addAll(stylesheet._otherRules);

      // Evaluate matching only on candidate rules
      int index = 0;
      for (final entry in candidates) {
        if (entry.key.matches(fiber)) {
          matchedStyles.add((entry.key, entry.value, index));
        }
        index++;
      }

      // Sort matching rules by Specificity (ascending), then by declaration
      // index.
      matchedStyles.sort((a, b) {
        final cmp = a.$1.specificity.compareTo(b.$1.specificity);
        if (cmp != 0) return cmp;
        return a.$3.compareTo(
          b.$3,
        ); // Source order fallback: later in stylesheet wins
      });
    }

    // Fold stylesheet styles
    Style resolvedStyle = const Style();
    for (final match in matchedStyles) {
      resolvedStyle = resolvedStyle + match.$2;
    }

    // Merge with widget inline overrides (highest specificity)
    if (styles != null) {
      resolvedStyle = resolvedStyle + styles!;
    }

    return resolvedStyle;
  }
}

/// Local helper hook to compute and cache the hash of an [iterable] by
/// reference.
///
/// If the reference to [iterable] remains identical to the previous render,
/// it returns the cached hash. Otherwise, it recalculates the hash and updates
/// the cache.
int? useObjectHash(Iterable<Object>? iterable) {
  final prevRef = useRef<Iterable<Object>?>(null);
  final prevHashRef = useRef<int?>(null);

  if (iterable == null) return null;

  if (identical(prevRef.value, iterable)) {
    return prevHashRef.value;
  }

  final hash = Object.hashAll(iterable);
  prevRef.value = iterable;
  prevHashRef.value = hash;
  return hash;
}
