import 'package:reactor_ui/reactor_ui.dart';

/// A reactor_ui widget (native / `dart:ui` only) that hosts a GPU rendering
/// subtree and presents its off-screen texture as the [View]'s bottom-most
/// compositor layer via `SceneBuilder.addTexture` (zero-copy).
class GpuCanvas extends StatelessWidget {
  /// Identifies the off-screen GPU texture to composite as the [View]
  /// background.
  final TextureSource source;

  /// The GPU hierarchy subtree.
  final Component? child;

  /// The optional Portal exit to render.
  final Portal? portal;

  const GpuCanvas({super.key, required this.source, this.child, this.portal});

  @override
  Record? get props => (source, portal, child);

  @override
  Component? build() {
    final view = useContext(viewContext);

    // Set the texture ID directly during build so it is available for layout/composite immediately
    view?.setBackgroundTexture(source.textureId);

    // Clean up when unmounted
    useEffect(() {
      return () => view?.setBackgroundTexture(null);
    }, [view]);

    final constraints = useContext(constraintsContext);

    return Render(
      measure: (_) => Layout(size: constraints.maxSize),
      child: portal != null
          ? Unquote(portal: portal!, children: [?child])
          : child,
    );
  }
}
