import 'package:reactor_ui/reactor_ui.dart';

/// The stylesheet context key used to pass the active [StyleSheet] down the
/// component tree.
final styleSheetContext = createContext<StyleSheet?>(null, 'StyleSheetContext');

/// A compiled rule in the stylesheet containing a selector and the
/// original style.
class ResolvedRule<E> {
  final Selector<E> selector;
  final Style style;

  ResolvedRule(this.selector, this.style);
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
  final Map<(Type, int?), Style> _resolvedCache = {};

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

  /// Resolves the merged [Style] from the stylesheet for the given context.
  ///
  /// Leverages [_resolvedCache] if [hasComplexRules] is false.
  Style resolveStyle(IFiber fiber, MatchContext ctx) {
    if (hasComplexRules) {
      return _resolveStyleNoCache(fiber, ctx);
    }
    final classesHash = ctx.classes == null
        ? null
        : Object.hashAll(ctx.classes!);
    final key = (ctx.widget.runtimeType, classesHash);
    var cached = _resolvedCache[key];
    if (cached == null) {
      cached = _resolveStyleNoCache(fiber, ctx);
      _resolvedCache[key] = cached;
    }
    return cached;
  }

  Style _resolveStyleNoCache(IFiber fiber, MatchContext ctx) {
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

    // Merge all matched styles in specificity order.
    Style merged = const Style();
    for (final match in matchedRules) {
      merged = merged.merge(match.$1.style);
    }

    return merged;
  }
}

/// Resolves matched stylesheet rules and inline styles, then merges them
/// into a single [Style]. Returns the final merged style.
Style _resolveAndMergeStyles(
  StyleSheet<dynamic>? stylesheet,
  IFiber fiber,
  MatchContext ctx,
  Style? inlineStyle,
) {
  if (stylesheet == null) {
    return inlineStyle ?? const Style();
  }

  final sheetStyle = stylesheet.resolveStyle(fiber, ctx);

  if (inlineStyle == null) {
    return sheetStyle;
  }

  // Inline style overrides (highest specificity) merge on top.
  return sheetStyle.merge(inlineStyle);
}

/// Public hook to resolve styles from the current StyleSheet context and
/// inline style overrides.
///
/// Returns a [ResolvedStyle] containing the merged style, or null if no
/// styling applies.
ResolvedStyle? useResolvedStyle({List<Object>? classes, Style? inlineStyle}) {
  final stylesheet = useContext(styleSheetContext);
  final parentConstraints = useContext(constraintsContext);

  final fiber = useFiber();
  final siblingMetadata = useContext(siblingMetadataContext);

  final ctx = MatchContext.resolve(fiber, classes);
  final classesHash = useObjectHash(classes);

  final resolvedStyle = useMemo(
    () => _resolveAndMergeStyles(stylesheet, fiber, ctx, inlineStyle),
    [stylesheet, classesHash, inlineStyle, siblingMetadata],
  );

  if (stylesheet == null && inlineStyle == null) return null;
  if (resolvedStyle.isEmpty) return null;

  // Enforce constraints against parent constraints
  BoxConstraints? enforcedConstraints;
  final resolved = resolvedStyle.resolvedConstraints;
  if (resolved != null) {
    enforcedConstraints = parentConstraints.enforce(resolved);
  }

  return ResolvedStyle(
    style: resolvedStyle,
    enforcedConstraints: enforcedConstraints,
  );
}

class ResolvedStyle {
  final Style style;
  final BoxConstraints? enforcedConstraints;

  const ResolvedStyle({required this.style, this.enforcedConstraints});

  Component apply(Component child) {
    Component result = child;

    final hasVisuals =
        style.background != null ||
        style.border != null ||
        style.borderRadius != null ||
        style.boxShadow != null;

    final hasConstraints = enforcedConstraints != null;
    final hasPadding =
        style.padding != null && style.padding != EdgeInsets.zero;

    final isNoop =
        !hasVisuals &&
        !hasConstraints &&
        !hasPadding &&
        style.textStyle == null;

    if (!isNoop) {
      if (style.textStyle != null) {
        result = DefaultTextStyle(style: style.textStyle!, child: result);
      }

      if (hasVisuals || hasConstraints || hasPadding) {
        result = Render(
          child: hasPadding
              ? Padding(padding: style.padding!, child: result)
              : result,
          constraints: enforcedConstraints,
          painter: hasVisuals
              ? StylePainter(
                  color: style.background,
                  border: style.border,
                  borderRadius: style.borderRadius,
                  boxShadow: style.boxShadow,
                )
              : null,
          delegate: const DecoratedBoxLayoutDelegate(),
        );
      }
    }

    if (style.align != null) {
      result = Align(alignment: style.align!, child: result);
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
