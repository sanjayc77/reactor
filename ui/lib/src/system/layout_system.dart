import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import '../services/view.dart';

/// The core layout and painting system for Reactor UI.
///
/// This component encapsulates the top-level layout reduction pass and
/// the recursive painting of the resulting [Layout] tree into a
/// [ui.FlutterView].
class LayoutSystem extends Component {
  final Component child;
  final View view;

  const LayoutSystem({
    required this.child,
    required this.view,
  });

  @override
  get props => (child, view);

  @override
  Map<String, dynamic> toDebugJSON() => {
        ...super.toDebugJSON(),
        'viewId': view.viewId,
      };

  @override
  Iterable<Component>? render() {
    final (constraints, setConstraints) = useState(view.constraints);
    final lastLayoutRef = useRef<Layout?>(null);

    useResource((dispose) {
      void listener() => setConstraints(view.constraints);
      view.addListener(listener);
      dispose(() => view.removeListener(listener));
    }, [view]);

    return [
      Gather<Layout>(
        children: [
          ContextProvider<BoxConstraints>(
            context: constraintsContext,
            value: constraints,
            child: child,
          ),
        ],
        then: (results) => _paint(results, Theme.of(), lastLayoutRef),
      )
    ];
  }

  Iterable<Component>? _paint(
      List<Layout> results, ThemeData theme, Ref<Layout?> lastLayoutRef) {
    assert(
      results.length == 1,
      'LayoutSystem expected 1 result, got ${results.length}',
    );
    // Ensure we have a view to render into. On some platforms (like macOS),
    // views might be empty during the very first reconciliation pass.
    if (results.isNotEmpty) {
      final layout = results.first;

      final lastLayout = lastLayoutRef.value;
      if (lastLayout != null &&
          (identical(layout, lastLayout) || layout == lastLayout)) {
        // Layout did not change, bypass painting completely!
        return null;
      }

      lastLayoutRef.value = layout;

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);

      // Scale logical pixels to physical pixels
      final ratio = view.devicePixelRatio;
      canvas.scale(ratio, ratio);

      /// Recursively paint the layout tree.
      paintNode(canvas, ui.Offset.zero, layout, theme);

      final picture = recorder.endRecording();
      view.render(picture, layout);
    }
    return null;
  }

  static void paintNode(ui.Canvas canvas, ui.Offset accumulatedOffset,
      Layout layout, ThemeData theme) {
    final currentOffset = accumulatedOffset + layout.offset;

    final opacity = layout.opacity;
    if (opacity != null && opacity <= 0.0) return;

    final hasTransform = layout.transform != null;
    // Honor the developer's request for an explicit compositor layer.
    final useLayer = layout.isLayer;

    if (hasTransform) {
      canvas.save();
      // Apply transform around the top-left of the layout's position
      canvas.translate(currentOffset.dx, currentOffset.dy);
      canvas.transform(layout.transform!.storage);
      canvas.translate(-currentOffset.dx, -currentOffset.dy);
    }

    if (useLayer) {
      // Create a paint with the accumulated opacity, or a default paint if 1.0.
      final paint = ui.Paint();
      if (opacity != null && opacity < 1.0) {
        paint.color = ui.Color.fromRGBO(0, 0, 0, opacity);
      }
      canvas.saveLayer(currentOffset & layout.size, paint);
    }

    // 1. Draw current node
    // Use the theme captured by the layout node (from its original component's
    // context), or fall back to the theme propagated from the parent.
    final effectiveTheme = layout.theme ?? theme;
    layout.draw?.call(canvas, currentOffset, layout, effectiveTheme);

    // 2. Draw children recursively
    if (layout.children != null) {
      for (final child in layout.children!) {
        paintNode(canvas, currentOffset, child, effectiveTheme);
      }
    }

    if (useLayer) {
      canvas.restore();
    }

    if (hasTransform) {
      canvas.restore();
    }
  }
}
