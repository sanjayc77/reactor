import 'dart:js_interop';
import 'package:gpuweb_js/gpuweb_js.dart';
// ignore: implementation_imports
import 'package:gpuweb_js/src/js/webgpu.dart';
import '../gpu_platform.dart';

/// Instantiates the web browser WebGPU platform.
GpuPlatform getGpuPlatform() => WebGpuPlatform();

/// Web-specific GPU platform implementation using WebGPU JS interop.
class WebGpuPlatform extends GpuPlatform implements WebPlatformOps {
  @override
  Object? webConfigureCanvas(
    Object? context,
    GpuDevice device,
    Object canvas,
    GpuTextureFormat format,
  ) {
    final ctx = context as WebGpuCanvasContext? ??
        WebGpuCanvasContext.fromCanvas(canvas as JSObject);
    ctx.configure(device: device as WebGpuDevice, format: format);
    return ctx;
  }

  @override
  GpuTextureView webAcquireTextureView(Object? context) {
    final ctx = context as WebGpuCanvasContext?;
    if (ctx == null) {
      return FakeGpuTextureView();
    }
    return WebGpuCanvasTextureView(ctx);
  }

  @override
  void webUnconfigureCanvas(Object? context) {
    (context as WebGpuCanvasContext?)?.unconfigure();
  }
}

/// A fake texture view returned when running without a configured canvas
/// context.
class FakeGpuTextureView implements GpuTextureView {
  @override
  String label = 'FakeGpuTextureView';
}

/// A dynamic texture view wrapper that retrieves the current texture view
/// on demand.
///
/// Required for WebGPU on the web because canvas textures are transient.
class WebGpuCanvasTextureView implements WebGpuTextureView {
  final WebGpuCanvasContext _context;

  /// Creates a new [WebGpuCanvasTextureView] wrapping the given canvas
  /// context.
  WebGpuCanvasTextureView(this._context);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WebGpuCanvasTextureView && _context == other._context);

  @override
  int get hashCode => _context.hashCode;

  @override
  JsGpuTextureView get jsView {
    final texture = _context.getCurrentTexture();
    final view = texture.createView();
    // ignore: invalid_use_of_internal_member
    return (view).jsView;
  }

  @override
  String get label => 'WebGpuCanvasTextureView';

  @override
  set label(String value) {}
}
