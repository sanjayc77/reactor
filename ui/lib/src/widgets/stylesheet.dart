import 'package:reactor_ui/reactor_ui.dart';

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

/// A compiled rule in the stylesheet containing a selector, the original style,
/// and pre-merged mergeable/other tags.
class ResolvedRule<E> {
  final Selector<E> selector;
  final Style style;

  /// Pre-merged mergeable tags, keyed by their runtimeType.
  /// Typically contains at most one entry for [Tag].
  final Map<Type, WidgetTag>? mergeableTags;

  /// Non-mergeable tags (like [AlignTag]).
  final List<WidgetTag>? otherTags;

  ResolvedRule(this.selector, this.style)
    : mergeableTags = _computeMergeable(style.tags),
      otherTags = _computeOthers(style.tags);

  static Map<Type, WidgetTag>? _computeMergeable(List<WidgetTag> tags) {
    Map<Type, WidgetTag>? accum;
    for (final tag in tags) {
      if (tag is MergeableTag) {
        accum ??= {};
        final existing = accum[tag.runtimeType];
        if (existing != null) {
          accum[tag.runtimeType] =
              (existing as MergeableTag).merge(tag) as WidgetTag;
        } else {
          accum[tag.runtimeType] = tag;
        }
      }
    }
    return accum;
  }

  static List<WidgetTag>? _computeOthers(List<WidgetTag> tags) {
    List<WidgetTag>? others;
    for (final tag in tags) {
      if (tag is! MergeableTag) {
        others ??= [];
        others.add(tag);
      }
    }
    return others;
  }
}

/// A stylesheet containing selectors mapped to [Style]s.
class StyleSheet<E> {
  final Map<Selector<E>, Style> rules;
  final bool hasComplexRules;

  // Pre-computed rule indices for fast lookup, pre-sorted by specificity.
  final Map<String, List<ResolvedRule<E>>> _rulesById = {};
  final Map<Object, List<ResolvedRule<E>>> _rulesByClass = {};
  final Map<Type, List<ResolvedRule<E>>> _rulesByType = {};
  final List<ResolvedRule<E>> _otherRules = [];

  // Global resolution cache for simple rules.
  // Keys are (widgetType, classesHash).
  final Map<(Type, int?), List<WidgetTag>> _resolvedCache = {};

  StyleSheet(this.rules)
    : hasComplexRules = rules.keys.any((s) => s.isComplex) {
    for (final entry in rules.entries) {
      final selector = entry.key;
      final resolved = ResolvedRule(selector, entry.value);
      bool indexed = false;

      final id = selector.primaryId;
      if (id != null) {
        _rulesById.putIfAbsent(id, () => []).add(resolved);
        indexed = true;
      }

      final classes = selector.primaryClasses;
      if (classes != null && classes.isNotEmpty) {
        for (final c in classes) {
          _rulesByClass.putIfAbsent(c, () => []).add(resolved);
        }
        indexed = true;
      }

      final types = selector.primaryTypes;
      if (types != null && types.isNotEmpty) {
        for (final t in types) {
          _rulesByType.putIfAbsent(t, () => []).add(resolved);
        }
        indexed = true;
      }

      if (!indexed) {
        _otherRules.add(resolved);
      }
    }

    // Pre-sort all indexed lists by specificity at construction time so
    // resolution can iterate in order without runtime sorting.
    int cmpBySpec(ResolvedRule<E> a, ResolvedRule<E> b) =>
        a.selector.specificity.compareTo(b.selector.specificity);

    for (final list in _rulesById.values) {
      list.sort(cmpBySpec);
    }
    for (final list in _rulesByClass.values) {
      list.sort(cmpBySpec);
    }
    for (final list in _rulesByType.values) {
      list.sort(cmpBySpec);
    }
    _otherRules.sort(cmpBySpec);
  }

  /// Resolves the styling tags from the stylesheet for the given context.
  ///
  /// Leverages [_resolvedCache] if [hasComplexRules] is false.
  List<WidgetTag> resolveStylesheetTags(IFiber fiber, MatchContext ctx) {
    if (hasComplexRules) {
      return _resolveStylesheetTagsNoCache(fiber, ctx);
    }
    final classesHash = ctx.classes == null
        ? null
        : Object.hashAll(ctx.classes!);
    final key = (ctx.widget.runtimeType, classesHash);
    var cached = _resolvedCache[key];
    if (cached == null) {
      cached = _resolveStylesheetTagsNoCache(fiber, ctx);
      _resolvedCache[key] = cached;
    }
    return cached;
  }

  List<WidgetTag> _resolveStylesheetTagsNoCache(
    IFiber fiber,
    MatchContext ctx,
  ) {
    // Collect candidate rules using indices.
    final candidates = <ResolvedRule<dynamic>>{};

    if (ctx.id != null) {
      final idRules = _rulesById[ctx.id];
      if (idRules != null) candidates.addAll(idRules);
    }

    if (ctx.classes != null) {
      for (final c in ctx.classes!) {
        final classRules = _rulesByClass[c];
        if (classRules != null) candidates.addAll(classRules);
      }
    }

    final typeRules = _rulesByType[ctx.widget.runtimeType];
    if (typeRules != null) candidates.addAll(typeRules);

    candidates.addAll(_otherRules);

    // Filter to matching rules and sort by specificity.
    final matchedRules = <(ResolvedRule<dynamic>, int)>[];
    int index = 0;
    for (final rule in candidates) {
      if (rule.selector.matchesCtx(fiber, ctx)) {
        matchedRules.add((rule, index));
      }
      index++;
    }

    matchedRules.sort((a, b) {
      final cmp = a.$1.selector.specificity.compareTo(
        b.$1.selector.specificity,
      );
      if (cmp != 0) return cmp;
      return a.$2.compareTo(b.$2);
    });

    // Merge pre-merged rules and others directly.
    final result = <WidgetTag>[];
    final mergeableAccum = <Type, WidgetTag>{};

    for (final match in matchedRules) {
      final rule = match.$1;
      final mergeables = rule.mergeableTags;
      if (mergeables != null) {
        for (final entry in mergeables.entries) {
          final existing = mergeableAccum[entry.key];
          if (existing != null) {
            mergeableAccum[entry.key] =
                (existing as MergeableTag).merge(entry.value) as WidgetTag;
          } else {
            mergeableAccum[entry.key] = entry.value;
          }
        }
      }
      final others = rule.otherTags;
      if (others != null) {
        result.addAll(others);
      }
    }

    // Append merged tags
    result.addAll(mergeableAccum.values);

    return result;
  }
}

/// Resolves matched stylesheet rules and inline styles, then groups and
/// merges mergeable tags in a single pass. Returns the final list of
/// [WidgetTag]s to apply.
List<WidgetTag> _resolveAndMergeTags(
  StyleSheet<dynamic>? stylesheet,
  IFiber fiber,
  MatchContext ctx,
  Style? styles,
) {
  if (stylesheet == null) {
    if (styles == null) return const [];
    final result = <WidgetTag>[];
    final mergeableAccum = <Type, WidgetTag>{};
    for (final tag in styles.tags) {
      if (tag is MergeableTag) {
        final existing = mergeableAccum[tag.runtimeType];
        if (existing != null) {
          mergeableAccum[tag.runtimeType] =
              (existing as MergeableTag).merge(tag) as WidgetTag;
        } else {
          mergeableAccum[tag.runtimeType] = tag;
        }
      } else {
        result.add(tag);
      }
    }
    result.addAll(mergeableAccum.values);
    return result;
  }

  final stylesheetTags = stylesheet.resolveStylesheetTags(fiber, ctx);

  if (styles == null) {
    return stylesheetTags;
  }

  // Merge inline style overrides (highest specificity) with stylesheet tags
  final result = <WidgetTag>[];
  final mergeableAccum = <Type, WidgetTag>{};

  for (final tag in stylesheetTags) {
    if (tag is MergeableTag) {
      mergeableAccum[tag.runtimeType] = tag;
    } else {
      result.add(tag);
    }
  }

  for (final tag in styles.tags) {
    if (tag is MergeableTag) {
      final existing = mergeableAccum[tag.runtimeType];
      if (existing != null) {
        mergeableAccum[tag.runtimeType] =
            (existing as MergeableTag).merge(tag) as WidgetTag;
      } else {
        mergeableAccum[tag.runtimeType] = tag;
      }
    } else {
      result.add(tag);
    }
  }

  // Append merged tags
  result.addAll(mergeableAccum.values);

  return result;
}

/// Public hook to resolve style tags from the current StyleSheet context and
/// inline style overrides.
///
/// Returns a [ResolvedStyle] containing the pre-merged tags, or null if no
/// styling applies.
ResolvedStyle? useResolvedStyle({List<Object>? classes, Style? inlineStyle}) {
  final stylesheet = useContext(styleSheetContext);
  final parentConstraints = useContext(constraintsContext);

  final fiber = useFiber();
  final siblingMetadata = useContext(siblingMetadataContext);

  final ctx = MatchContext.resolve(fiber, classes);
  final classesHash = useObjectHash(classes);

  final resolvedTags = useMemo(
    () => _resolveAndMergeTags(stylesheet, fiber, ctx, inlineStyle),
    [stylesheet, classesHash, inlineStyle, siblingMetadata],
  );

  if (stylesheet == null && inlineStyle == null) return null;
  if (resolvedTags.isEmpty) return null;

  // Split resolvedTags into Tag? and List<WidgetTag>? otherTags
  Tag? mergedTag;
  List<WidgetTag>? otherTags;

  for (final tag in resolvedTags) {
    if (tag is Tag) {
      mergedTag = mergedTag?.merge(tag) ?? tag;
    } else {
      otherTags ??= [];
      otherTags.add(tag);
    }
  }

  // Enforce constraints against parent constraints
  BoxConstraints? enforcedConstraints;
  if (mergedTag?.constraints != null) {
    enforcedConstraints = parentConstraints.enforce(mergedTag!.constraints!);
  }

  return ResolvedStyle(
    mergedTag: mergedTag,
    otherTags: otherTags,
    enforcedConstraints: enforcedConstraints,
  );
}

class ResolvedStyle {
  final Tag? mergedTag;
  final List<WidgetTag>? otherTags;
  final BoxConstraints? enforcedConstraints;

  const ResolvedStyle({
    this.mergedTag,
    this.otherTags,
    this.enforcedConstraints,
  });

  Component apply(Component child) {
    Component result = child;

    if (mergedTag != null) {
      final t = mergedTag!;
      final hasVisuals =
          t.color != null ||
          t.border != null ||
          t.borderRadius != null ||
          t.boxShadow != null;

      final hasConstraints = t.constraints != null;
      final hasPadding = t.padding != null && t.padding != EdgeInsets.zero;

      final isNoop =
          !hasVisuals && !hasConstraints && !hasPadding && t.textStyle == null;

      if (!isNoop) {
        if (t.textStyle != null) {
          result = DefaultTextStyle(style: t.textStyle!, child: result);
        }

        if (hasVisuals || hasConstraints || hasPadding) {
          result = Render(
            child: hasPadding
                ? Padding(padding: t.padding!, child: result)
                : result,
            constraints: enforcedConstraints,
            painter: hasVisuals
                ? StylePainter(
                    color: t.color,
                    border: t.border,
                    borderRadius: t.borderRadius,
                    boxShadow: t.boxShadow,
                  )
                : null,
            delegate: const DecoratedBoxLayoutDelegate(),
          );
        }
      }
    }

    if (otherTags != null) {
      for (final tag in otherTags!.reversed) {
        result = tag.apply(result);
      }
    }

    return result;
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
