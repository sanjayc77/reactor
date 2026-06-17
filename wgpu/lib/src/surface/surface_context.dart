import 'package:gpux/gpux.dart';
import 'package:reactor_core/reactor_core.dart';

/// Platform-independent representation of a GPU presentation surface target.
sealed class GpuSurfaceTarget {
  /// Base constructor for [GpuSurfaceTarget].
  const GpuSurfaceTarget();
}

/// Target representation for native window swapchains.
class NativeSurfaceTarget extends GpuSurfaceTarget {
  /// The native window handle (e.g. HWND, NSView*, X11 window pointer).
  final int windowHandle;

  /// Creates a native surface target using [windowHandle].
  const NativeSurfaceTarget(this.windowHandle);
}

/// Target representation for browser canvas swapchains.
class WebSurfaceTarget extends GpuSurfaceTarget {
  /// The HTMLCanvasElement JS interop object.
  final Object canvas;

  /// Creates a web surface target using [canvas].
  const WebSurfaceTarget(this.canvas);
}

/// Target representation for testing or fallback environments.
class MockSurfaceTarget extends GpuSurfaceTarget {
  /// Description or identifier of the mock target.
  final String label;

  /// Creates a mock surface target for testing with an optional [label].
  const MockSurfaceTarget([this.label = 'mock']);
}

/// Metadata and attachment handles for the active drawing surface.
class GpuSurfaceContext {
  /// Surface width in physical pixels.
  final int width;

  /// Surface height in physical pixels.
  final int height;

  /// Layout scaling factor.
  final double pixelRatio;

  /// The color format of the surface swapchain.
  final GpuTextureFormat format;

  /// The active texture view for the current frame's color back-buffer.
  final GpuTextureView? colorView;

  /// An optional depth-stencil texture view for depth testing.
  /// No resource is allocated if depth testing is disabled
  /// (i.e. format is null).
  final GpuTextureView? depthView;

  /// Callback to signal frame presentation (e.g. native FFI swapchains).
  final void Function() swap;

  /// Creates a surface context.
  const GpuSurfaceContext({
    required this.width,
    required this.height,
    required this.pixelRatio,
    required this.format,
    this.colorView,
    this.depthView,
    required this.swap,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GpuSurfaceContext &&
          runtimeType == other.runtimeType &&
          width == other.width &&
          height == other.height &&
          pixelRatio == other.pixelRatio &&
          format == other.format &&
          colorView == other.colorView &&
          depthView == other.depthView;

  @override
  int get hashCode =>
      width.hashCode ^
      height.hashCode ^
      pixelRatio.hashCode ^
      format.hashCode ^
      colorView.hashCode ^
      depthView.hashCode;
}

/// The global context holding the [GpuSurfaceContext]
/// for the rendering subtree.
final gpuSurfaceContext = createContext<GpuSurfaceContext?>(
  null,
  'gpuSurfaceContext',
);

/// Hook to retrieve the current surface metadata and render targets.
/// Throws a [StateError] if called outside of a [GPUSurface] component tree.
GpuSurfaceContext useGPUSurfaceContext() {
  final ctx = useContext(gpuSurfaceContext);
  if (ctx == null) {
    throw StateError(
      'useGPUSurfaceContext must be called within a GPUSurface tree.',
    );
  }
  return ctx;
}
