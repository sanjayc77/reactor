import 'package:gpux/gpux.dart';
import 'surface_target.dart';

/// Fallback native swapchain operations for non-native platforms (web, or
/// headless environments without `dart:ffi`).
///
/// These report an unsupported device, so [NativeSurfaceTarget] degrades to
/// mock view mode. Signatures MUST match `native_swapchain_ops_native.dart`.

/// Returns the wgpu device handle, or null if [device] is not a native wgpu
/// device. Always null on non-native platforms.
int? nativeDeviceHandle(GpuDevice device) => null;

/// Creates a native swapchain surface. Returns the surface id, or 0 on
/// failure. Always 0 on non-native platforms.
int nativeCreateSwapchain(
  int deviceHandle,
  int windowHandle,
  int width,
  int height,
) => 0;

/// Resizes an existing native swapchain. Returns true on success. Always false
/// on non-native platforms.
bool nativeResizeSwapchain(int surfaceId, int width, int height) => false;

/// Acquires the current frame's back-buffer texture view from a native
/// swapchain. Returns a mock view on non-native platforms.
GpuTextureView nativeAcquireTextureView(int surfaceId) =>
    MockGpuTextureView();

/// Presents the current frame of a native swapchain. No-op on non-native
/// platforms.
void nativePresent(int surfaceId) {}

/// Destroys a native swapchain surface. No-op on non-native platforms.
void nativeDestroySwapchain(int surfaceId) {}

/// Returns the last native wgpu error message. Empty on non-native platforms.
String nativeLastError() => '';
