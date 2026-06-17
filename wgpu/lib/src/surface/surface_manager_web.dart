import 'dart:js_interop';
import 'package:gpuweb_js/gpuweb_js.dart';
import 'surface_context.dart';
import 'surface_manager_interface.dart';

/// Web implementation of the surface manager coordinating with browser canvas.
class WebGpuSurfaceManager implements GpuSurfaceManager {
  WebGpuCanvasContext? _context;

  @override
  void configure({
    required GpuDevice device,
    required GpuTextureFormat format,
    required int width,
    required int height,
    required GpuSurfaceTarget target,
  }) {
    if (target is WebSurfaceTarget) {
      _context ??= WebGpuCanvasContext.fromCanvas(target.canvas as JSObject);
      _context!.configure(device: device as WebGpuDevice, format: format);
    } else if (target is MockSurfaceTarget) {
      // No-op mock fallback during testing.
    } else {
      throw ArgumentError(
        'WebGpuSurfaceManager requires WebSurfaceTarget or MockSurfaceTarget.',
      );
    }
  }

  @override
  GpuTextureView getCurrentTextureView() {
    if (_context == null) {
      // In mock mode without a WebSurfaceTarget canvas context,
      // return mock view.
      return FakeGpuTextureView();
    }
    final texture = _context!.getCurrentTexture();
    return texture.createView();
  }

  @override
  void present() {
    // The browser presents/swaps swapchain frames automatically.
  }

  @override
  void dispose() {
    if (_context != null) {
      _context!.unconfigure();
      _context = null;
    }
  }
}

/// A fake texture view returned when running in mock target mode.
class FakeGpuTextureView implements GpuTextureView {
  @override
  String label = 'FakeGpuTextureView';
}

/// Creates a platform-appropriate surface manager (web implementation).
GpuSurfaceManager createSurfaceManager() => WebGpuSurfaceManager();
