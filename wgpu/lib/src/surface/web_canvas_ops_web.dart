import 'dart:js_interop';
import 'package:gpuweb_js/gpuweb_js.dart';
// ignore: implementation_imports
import 'package:gpuweb_js/src/js/webgpu.dart';

/// Web canvas operations backed by a browser canvas `GPUCanvasContext`.
///
/// Signatures MUST match `web_canvas_ops.dart` (the stub).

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
  /// [_context].
  WebGpuCanvasTextureView(this._context);

  @override
  bool operator ==(Object other) {
    final res =
        identical(this, other) ||
        (other is WebGpuCanvasTextureView && _context == other._context);
    return res;
  }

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

/// Configures (or reuses) a web canvas `GPUCanvasContext` against [device].
/// Returns the opaque context object, creating it from [canvas] on first use.
Object? webConfigureCanvas(
  Object? context,
  GpuDevice device,
  Object canvas,
  GpuTextureFormat format,
) {
  final ctx =
      context as WebGpuCanvasContext? ??
      WebGpuCanvasContext.fromCanvas(canvas as JSObject);
  ctx.configure(device: device as WebGpuDevice, format: format);
  return ctx;
}

/// Acquires a texture view from a web canvas context. The returned view
/// resolves the current canvas texture on demand. Returns a
/// [FakeGpuTextureView] if [context] is null (unconfigured).
GpuTextureView webAcquireTextureView(Object? context) {
  final ctx = context as WebGpuCanvasContext?;
  if (ctx == null) {
    return FakeGpuTextureView();
  }
  return WebGpuCanvasTextureView(ctx);
}

/// Unconfigures and releases a web canvas context.
void webUnconfigureCanvas(Object? context) {
  (context as WebGpuCanvasContext?)?.unconfigure();
}
