import 'package:wgpu/wgpu.dart';
import 'package:wgpu/wgpu_ffi.dart' as ffi;

/// Native swapchain operations backed by the `wgpu` FFI.
///
/// Signatures MUST match `native_swapchain_ops.dart` (the stub).

/// Returns the wgpu device handle, or null if [device] is not a [WgpuDevice].
int? nativeDeviceHandle(GpuDevice device) =>
    device is WgpuDevice ? device.handle : null;

/// Creates a native swapchain surface. Returns the surface id, or 0 on
/// failure.
int nativeCreateSwapchain(
  int deviceHandle,
  int windowHandle,
  int width,
  int height,
) =>
    ffi.wgpu_create_swapchain_surface(
      deviceHandle,
      windowHandle,
      width,
      height,
    );

/// Resizes an existing native swapchain. Returns true on success.
bool nativeResizeSwapchain(int surfaceId, int width, int height) =>
    ffi.wgpu_swapchain_resize(surfaceId, width, height) != 0;

/// Acquires the current frame's back-buffer texture view from a native
/// swapchain. Throws if the view cannot be acquired.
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

/// Presents the current frame of a native swapchain.
void nativePresent(int surfaceId) => ffi.wgpu_swapchain_present(surfaceId);

/// Destroys a native swapchain surface.
void nativeDestroySwapchain(int surfaceId) =>
    ffi.wgpu_swapchain_destroy(surfaceId);

/// Returns the last native wgpu error message.
String nativeLastError() => ffi.wgpuLastError() ?? '';
