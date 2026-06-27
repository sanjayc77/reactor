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
  ///
  /// This is the **positional/reflow** concern. Changing it (or [child])
  /// triggers a full re-measurement.
  final LayoutDelegate delegate;

  /// The painter that draws this node. This is a **visual/repaint** concern:
  /// changing it (with [delegate] and [child] unchanged) triggers a repaint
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
    this.delegate = const PassthroughLayoutDelegate(),
    this.painter,
    this.opacity,
    this.theme,
    this.data,
    this.isLayer = false,
    this.hitTestable = true,
  }) : super(key: key);

  @override
  Record? get props => (
    child,
    constraints,
    delegate,
    painter,
    opacity,
    theme,
    data,
    isLayer,
    hitTestable,
  );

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
    // identity of the inputs (delegate + child component).
    final cacheRef = useRef<_MeasuredCache?>(null);
    final innerConstraints = constraints ?? parentConstraints;

    Layout finalizeLayout(Layout base) {
      final effectiveOpacity =
          (opacity ?? base.opacity ?? 1.0) * inheritedOpacity;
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

    // --- Leaf node path (no Gather required) ------------------------------
    if (child == null) {
      final cached = cacheRef.value;
      final positionalUnchanged =
          cached != null &&
          cached.delegate == delegate &&
          cached.constraints == innerConstraints &&
          cached.child == null;

      final Layout base;
      if (positionalUnchanged) {
        base = cached.baseLayout;
      } else {
        base = delegate.performLayout(innerConstraints, const []);
        cacheRef.value = _MeasuredCache(
          delegate: delegate,
          child: null,
          results: const [],
          constraints: innerConstraints,
          baseLayout: base,
        );
      }

      return Yeet(value: finalizeLayout(base));
    }

    // Helper to check if lists contain identical items (by reference)
    bool isListIdentical(List<Layout> a, List<Layout> b) {
      if (a.length != b.length) return false;
      for (int i = 0; i < a.length; i++) {
        if (!identical(a[i], b[i])) return false;
      }
      return true;
    }

    // --- Non-leaf node path (always Gather to preserve child fibers) -------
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
        final cached = cacheRef.value;
        final positionalUnchanged =
            cached != null &&
            cached.delegate == delegate &&
            cached.constraints == innerConstraints &&
            identical(cached.child, child) &&
            isListIdentical(results, cached.results);

        final Layout base;
        if (positionalUnchanged) {
          base = cached.baseLayout;
        } else {
          base = delegate.performLayout(innerConstraints, results);
          cacheRef.value = _MeasuredCache(
            delegate: delegate,
            child: child,
            results: results,
            constraints: innerConstraints,
            baseLayout: base,
          );
        }

        return Yeet(value: finalizeLayout(base));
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
  final LayoutDelegate delegate;
  final Component? child;
  final List<Layout> results;
  final BoxConstraints constraints;
  final Layout baseLayout;

  const _MeasuredCache({
    required this.delegate,
    required this.child,
    required this.results,
    required this.constraints,
    required this.baseLayout,
  });
}
