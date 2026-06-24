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
    final constraints = useContext(constraintsContext);

    return Render(
      measure: (_) => Layout(
        size: constraints.maxSize,
        painter: GpuTexturePainter(source),
        data: GpuTextureLayoutData(textureSource: source),
      ),
      child: portal != null
          ? Unquote(portal: portal!, children: [?child])
          : child,
    );
  }
}

class GpuTexturePainter extends Painter {
  final TextureSource source;
  const GpuTexturePainter(this.source);

  @override
  void draw(PaintContext ctx, ui.Offset offset, Layout layout) {
    ctx.addTexture(source.textureId, offset, layout.size);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GpuTexturePainter && source == other.source);

  @override
  int get hashCode => source.hashCode;
}
