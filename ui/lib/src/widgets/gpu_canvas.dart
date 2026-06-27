import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';

/// A reactor_ui widget (native / `dart:ui` only) that hosts a GPU rendering
/// subtree and presents its off-screen texture as a compositor layer via
/// `SceneBuilder.addTexture` (zero-copy).
class GpuCanvas extends StatelessWidget {
  /// Identifies the off-screen GPU texture to composite.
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
    if (portal != null) {
      return Unquote(
        portal: portal!,
        children: [
          _GpuCanvasContent(
            portal: portal!,
            source: source,
            child: child,
          ),
        ],
      );
    }

    return Render(
      painter: GpuTexturePainter(source),
      delegate: const FillLayoutDelegate(),
      child: child,
    );
  }
}

class _GpuCanvasContent extends StatelessWidget {
  final Portal portal;
  final TextureSource source;
  final Component? child;

  const _GpuCanvasContent({
    required this.portal,
    required this.source,
    this.child,
  });

  @override
  Record? get props => (portal, source, child);

  @override
  Component? build() {
    final effectiveSource = useSignal<TextureSource>(portal) ?? source;

    return Render(
      painter: GpuTexturePainter(effectiveSource),
      delegate: const FillLayoutDelegate(),
      child: child,
    );
  }
}

class GpuTexturePainter extends Painter {
  final TextureSource source;
  const GpuTexturePainter(this.source);

  @override
  get props => (source,);

  @override
  void draw(PaintContext ctx, ui.Offset offset, Layout layout) {
    ctx.addTexture(source.textureId, offset, layout.size);
  }
}
