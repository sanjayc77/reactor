import 'dart:ui';

import 'package:reactor_ui/reactor_ui.dart';
import '../system/layout_traversal.dart';

/// A component that bridges the standard build tree with the layout and draw
/// passes.
///
/// It coordinates the measurement of itself and its children, then "yeets" the
/// resulting [Layout] data up the tree. These results are gathered by the
/// nearest ancestor boundary or the root renderer to construct the final
/// scene graph.
///
/// Visual concerns (`painter`, `opacity`, `theme`, `data`) are elevated to
/// direct props rather than being captured inside the [measure] closure. This
/// lets the framework distinguish a **visual-only change** (painter/opacity/
/// theme/data changed, but [measure] and [child] are identical) from a
/// **positional change** (measure or child changed):
///
/// - A visual-only change skips re-[Gather]ing the child subtree and
///   re-invoking [measure]; it reuses the cached child [Layout] results and
///   emits a fresh [Layout] with the new visual props via [Layout.copyWith].
///   This is the reflow/repaint separation: O(1) instead of O(child subtree).
/// - A positional change re-Gathers and re-measures as before.
class Render extends Component {
  final Component? child;

  /// The constraints to provide to the child.
  /// If null, the parent's constraints are passed through.
  final BoxConstraints? constraints;

  /// Defines how to measure this fragment and its children.
  /// If null, defaults to a passthrough that returns the first child's layout.
  ///
  /// This is the **positional/reflow** concern. Changing it (or [child])
  /// triggers a full re-measurement.
  final LayoutCallback measure;

  /// The painter that draws this node. This is a **visual/repaint** concern:
  /// changing it (with [measure] and [child] unchanged) triggers a repaint
  /// without reflowing the child subtree.
  final Painter? painter;

  /// A local opacity override applied to this node. Visual concern.
  final double? opacity;

  /// A theme override applied to this node. Visual concern.
  final ThemeData? theme;

  /// Arbitrary layout data attached to this node (e.g. for hit-testing or
  /// overlay anchoring). Treated as a visual concern for invalidation.
  final LayoutData? data;

  /// Whether this render node should force a compositor layer (saveLayer).
  final bool isLayer;

  /// Whether this render node should participate in hit testing.
  final bool hitTestable;

  const Render({
    Key? key,
    this.child,
    this.constraints,
    LayoutCallback? measure,
    this.painter,
    this.opacity,
    this.theme,
    this.data,
    this.isLayer = false,
    this.hitTestable = true,
  }) : measure = measure ?? passthrough,
       super(key: key);

  @override
  Map<String, dynamic> toDebugJSON() => {
    ...super.toDebugJSON(),
    'constraints': constraints.toString(),
    'isLayer': isLayer,
  };

  @override
  Iterable<Component>? render() {
    final fiber = useFiber();
    final inheritedTheme = useContext(themeContext);
    final inheritedOpacity = useContext(opacityContext);
    final parentConstraints = useContext(constraintsContext);

    // Cache of the last measured child-layout results, keyed by the positional
    // identity of the inputs (measure closure + child component). A visual-only
    // dirty reuses these without re-Gathering/re-measuring the child subtree.
    final cacheRef = useRef<_MeasuredCache?>(null);

    Layout buildLayout(List<Layout> results) {
      final base = measure(results);
      final effectiveOpacity =
          (base.opacity ?? opacity ?? 1.0) * inheritedOpacity;
      final finalized = base.copyWith(
        painter: painter ?? base.painter,
        opacity: effectiveOpacity,
        theme: theme ?? inheritedTheme,
        data: data ?? base.data,
        isLayer: isLayer,
        fiber: base.fiber ?? fiber,
        hitTestable: hitTestable && base.hitTestable,
      );
      registerLayout(fiber, finalized);
      return finalized;
    }

    // --- Visual-only fast path (repaint without reflow) -------------------
    // The reconciler dirtied us because a visual prop (painter/opacity/theme/
    // data) changed. If the positional inputs (measure + child) are identical,
    // reuse the cached child results and skip the Gather + child reconcile.
    final cached = cacheRef.value;
    final positionalUnchanged = cached != null &&
        identical(cached.measure, measure) &&
        identical(cached.child, child);

    // Leaf nodes never need to Gather; they only measure and draw themselves.
    if (child == null) {
      return Yeet(value: buildLayout(const []));
    }

    if (positionalUnchanged) {
      return Yeet(value: buildLayout(cached.results));
    }

    // --- Positional path (reflow) -----------------------------------------
    final innerConstraints = constraints ?? parentConstraints;

    return Gather<Layout>(
      children: [
        innerConstraints == parentConstraints
            ? child!
            : ContextProvider(
                context: constraintsContext,
                value: innerConstraints,
                child: child!,
              ),
      ],
      then: (results) {
        cacheRef.value = _MeasuredCache(
          measure: measure,
          child: child,
          results: results,
        );
        return Yeet(value: buildLayout(results));
      },
    );
  }

  /// Default layout measure that returns the first child's layout.
  static Layout passthrough(List<Layout> children) {
    if (children.isEmpty) return const Layout(size: Size.zero);
    return children.first;
  }
}

/// Cached result of a positional measurement, used to skip reflow on
/// visual-only changes.
class _MeasuredCache {
  final LayoutCallback measure;
  final Component? child;
  final List<Layout> results;

  const _MeasuredCache({
    required this.measure,
    required this.child,
    required this.results,
  });
}
