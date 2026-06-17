import 'package:wgpu/wgpu.dart';
import 'package:wgpu/wgpu_ffi.dart' as ffi;
import 'surface_context.dart';
import 'surface_manager_interface.dart';

class _FakeGpuTextureView implements GpuTextureView {
  @override
  String label = 'FakeGpuTextureView';
}

/// Native implementation of surface manager using wgpu FFI swapchains.
class NativeGpuSurfaceManager implements GpuSurfaceManager {
  int _surfaceId = 0;
  int _width = 0;
  int _height = 0;
  bool _isMockMode = false;

  @override
  void configure({
    required GpuDevice device,
    required GpuTextureFormat format,
    required int width,
    required int height,
    required GpuSurfaceTarget target,
  }) {
    if (device is! WgpuDevice || target is! NativeSurfaceTarget) {
      _isMockMode = true;
      _width = width;
      _height = height;
      return;
    }

    _isMockMode = false;
    final deviceHandle = device.handle;
    final windowHandle = target.windowHandle;

    if (_surfaceId == 0) {
      _surfaceId = ffi.wgpu_create_swapchain_surface(
        deviceHandle,
        windowHandle,
        width,
        height,
      );
      if (_surfaceId == 0) {
        throw StateError(
          'Failed to create native swapchain surface: '
          '${ffi.wgpuLastError()}',
        );
      }
      _width = width;
      _height = height;
    } else if (_width != width || _height != height) {
      final success = ffi.wgpu_swapchain_resize(_surfaceId, width, height);
      if (success == 0) {
        throw StateError(
          'Failed to resize native swapchain surface: '
          '${ffi.wgpuLastError()}',
        );
      }
      _width = width;
      _height = height;
    }
  }

  @override
  GpuTextureView getCurrentTextureView() {
    if (_isMockMode) {
      return _FakeGpuTextureView();
    }

    if (_surfaceId == 0) {
      throw StateError('Surface manager has not been configured.');
    }
    final viewHandle = ffi.wgpu_swapchain_get_texture_view(_surfaceId);
    if (viewHandle == 0) {
      throw StateError(
        'Failed to acquire texture view from native swapchain: '
        '${ffi.wgpuLastError()}',
      );
    }
    return WgpuTextureView.internal(viewHandle, label: 'Swapchain View');
  }

  @override
  void present() {
    if (!_isMockMode && _surfaceId != 0) {
      ffi.wgpu_swapchain_present(_surfaceId);
    }
  }

  @override
  void dispose() {
    if (!_isMockMode && _surfaceId != 0) {
      ffi.wgpu_swapchain_destroy(_surfaceId);
      _surfaceId = 0;
    }
  }
}

/// Creates a platform-appropriate surface manager (native implementation).
GpuSurfaceManager createSurfaceManager() => NativeGpuSurfaceManager();
