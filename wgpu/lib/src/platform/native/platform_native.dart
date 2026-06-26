import 'package:wgpu/wgpu.dart';
import 'package:wgpu/wgpu_ffi.dart' as ffi;
import '../gpu_platform.dart';

/// Instantiates the native desktop platform.
GpuPlatform getGpuPlatform() => NativeGpuPlatform();

/// Native-specific GPU platform implementation using wgpu FFI.
class NativeGpuPlatform extends GpuPlatform implements NativePlatformOps {
  @override
  int? nativeDeviceHandle(GpuDevice device) =>
      device is WgpuDevice ? device.handle : null;

  @override
  int nativeCreateSwapchain(
    int deviceHandle,
    int windowHandle,
    int width,
    int height,
  ) => ffi.wgpu_create_swapchain_surface(
    deviceHandle,
    windowHandle,
    width,
    height,
  );

  @override
  bool nativeResizeSwapchain(int surfaceId, int width, int height) =>
      ffi.wgpu_swapchain_resize(surfaceId, width, height) != 0;

  @override
  GpuTextureView nativeAcquireTextureView(int surfaceId) {
    final viewHandle = ffi.wgpu_swapchain_get_texture_view(surfaceId);
    if (viewHandle == 0) {
      throw StateError(
        'Failed to acquire texture view from native swapchain: '
        '${nativeLastError()}',
      );
    }
    return WgpuTextureView.internal(viewHandle, label: 'Swapchain View');
  }

  @override
  void nativePresent(int surfaceId) => ffi.wgpu_swapchain_present(surfaceId);

  @override
  void nativeDestroySwapchain(int surfaceId) =>
      ffi.wgpu_swapchain_destroy(surfaceId);

  @override
  String nativeLastError() => ffi.wgpuLastError() ?? '';

  @override
  bool isTextureViewDisposed(GpuTextureView view) {
    final Object resource = view;
    if (resource is WgpuResource) {
      return resource.isDisposed;
    }
    return false;
  }
}
