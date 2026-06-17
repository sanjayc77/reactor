import 'package:gpux/gpux.dart';
import 'surface_context.dart';

/// Cross-platform coordinator for presentation surface swapchains.
abstract class GpuSurfaceManager {
  /// Configures or resizes the drawing surface with the given device,
  /// dimensions, and platform target.
  void configure({
    required GpuDevice device,
    required GpuTextureFormat format,
    required int width,
    required int height,
    required GpuSurfaceTarget target,
  });

  /// Acquires the current frame's back-buffer texture view to draw into.
  GpuTextureView getCurrentTextureView();

  /// Presents the rendered frame to the display.
  void present();

  /// Releases swapchain resources.
  void dispose();
}
