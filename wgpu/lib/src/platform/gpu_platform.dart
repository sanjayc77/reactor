import 'package:gpux/gpux.dart';
import 'mock_gpu_texture_view.dart';

/// Base platform adapter defining stubs and fallbacks for all
/// platform-specific operations.
abstract class GpuPlatform {
  // --- Native Swapchain Stubs ---

  /// Returns the native wgpu device handle if available.
  int? nativeDeviceHandle(GpuDevice device) => null;

  /// Creates a native window-bound swapchain surface.
  int nativeCreateSwapchain(
    int deviceHandle,
    int windowHandle,
    int width,
    int height,
  ) => 0;

  /// Resizes a native swapchain.
  bool nativeResizeSwapchain(int surfaceId, int width, int height) => false;

  /// Acquires a back-buffer texture view from a native swapchain.
  GpuTextureView nativeAcquireTextureView(int surfaceId) =>
      MockGpuTextureView();

  /// Presents the rendered frame of a native swapchain.
  void nativePresent(int surfaceId) {}

  /// Destroys a native swapchain.
  void nativeDestroySwapchain(int surfaceId) {}

  /// Returns the last native error.
  String nativeLastError() => '';

  // --- Web Canvas Stubs ---

  /// Configures a web browser canvas against a WebGPU device.
  Object? webConfigureCanvas(
    Object? context,
    GpuDevice device,
    Object canvas,
    GpuTextureFormat format,
  ) => context;

  /// Acquires a texture view from a configured web canvas context.
  GpuTextureView webAcquireTextureView(Object? context) => MockGpuTextureView();

  /// Unconfigures and releases a web canvas.
  void webUnconfigureCanvas(Object? context) {}

  // --- Texture View ---

  /// Whether the texture view has been disposed.
  bool isTextureViewDisposed(GpuTextureView view) => false;
}

/// Interface contract for native desktop operations.
abstract interface class NativePlatformOps {
  /// Returns the native wgpu device handle.
  int? nativeDeviceHandle(GpuDevice device);

  /// Creates a native window-bound swapchain surface.
  int nativeCreateSwapchain(
    int deviceHandle,
    int windowHandle,
    int width,
    int height,
  );

  /// Resizes a native swapchain.
  bool nativeResizeSwapchain(int surfaceId, int width, int height);

  /// Acquires a back-buffer texture view from a native swapchain.
  GpuTextureView nativeAcquireTextureView(int surfaceId);

  /// Presents the rendered frame of a native swapchain.
  void nativePresent(int surfaceId);

  /// Destroys a native swapchain.
  void nativeDestroySwapchain(int surfaceId);

  /// Returns the last native error.
  String nativeLastError();

  /// Whether the texture view has been disposed.
  bool isTextureViewDisposed(GpuTextureView view);
}

/// Interface contract for web browser WebGPU operations.
abstract interface class WebPlatformOps {
  /// Configures a web browser canvas against a WebGPU device.
  Object? webConfigureCanvas(
    Object? context,
    GpuDevice device,
    Object canvas,
    GpuTextureFormat format,
  );

  /// Acquires a texture view from a configured web canvas context.
  GpuTextureView webAcquireTextureView(Object? context);

  /// Unconfigures and releases a web canvas.
  void webUnconfigureCanvas(Object? context);
}
