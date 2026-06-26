import 'package:gpux/gpux.dart';
import 'package:reactor_core/reactor_core.dart';

/// Per-frame render state for the active drawing surface.
///
/// A [SurfaceFrame] is an immutable snapshot of everything a downstream
/// renderer needs to draw and present a single frame: the color attachment
/// view to render into, an optional depth/stencil view, the surface
/// dimensions, and a [present] callback to advance to the next frame.
///
/// This is distinct from Reactor's context-propagation mechanism (also called
/// "context"); [SurfaceFrame] is the *value* carried by that mechanism.
class SurfaceFrame {
  /// Surface width in physical pixels.
  final int width;

  /// Surface height in physical pixels.
  final int height;

  /// Layout scaling factor.
  final double pixelRatio;

  /// The color format of the surface swapchain.
  final GpuTextureFormat format;

  final GpuTextureView? Function() _colorViewGetter;

  /// The active texture view for the current frame's color back-buffer.
  GpuTextureView? get colorView => _colorViewGetter();

  /// An optional depth-stencil texture view for depth testing.
  ///
  /// No resource is allocated if depth testing is disabled
  /// (i.e. [GpuSurface.depthStencilFormat] is null).
  final GpuTextureView? depthView;

  /// The background clear color.
  final GpuColor? backgroundColor;

  /// Callback to present the rendered frame and acquire the next back-buffer.
  ///
  /// Downstream renderers call this once they have submitted their command
  /// buffer for the frame.
  final void Function() present;

  /// Creates a surface frame snapshot.
  SurfaceFrame({
    required this.width,
    required this.height,
    required this.pixelRatio,
    required this.format,
    this.backgroundColor,
    required GpuTextureView? Function() colorView,
    this.depthView,
    required this.present,
  }) : _colorViewGetter = colorView;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SurfaceFrame &&
          runtimeType == other.runtimeType &&
          width == other.width &&
          height == other.height &&
          pixelRatio == other.pixelRatio &&
          format == other.format &&
          backgroundColor == other.backgroundColor &&
          colorView == other.colorView &&
          depthView == other.depthView;

  @override
  int get hashCode =>
      width.hashCode ^
      height.hashCode ^
      pixelRatio.hashCode ^
      format.hashCode ^
      backgroundColor.hashCode ^
      colorView.hashCode ^
      depthView.hashCode;
}

/// The Reactor context token carrying the current [SurfaceFrame].
final surfaceFrameContext = createContext<SurfaceFrame?>(
  null,
  'surfaceFrameContext',
);

/// Hook to retrieve the current surface frame.
///
/// Throws a [StateError] if called outside of a [GpuSurface] component tree.
SurfaceFrame useSurfaceFrame() {
  final frame = useContext(surfaceFrameContext);
  if (frame == null) {
    throw StateError(
      'useSurfaceFrame must be called within a GpuSurface tree.',
    );
  }
  return frame;
}
