import 'package:gpux/gpux.dart';
import 'surface_target.dart';

/// Fallback web canvas operations for non-web platforms (native, or headless
/// environments without `dart:js_interop`).
///
/// Signatures MUST match `web_canvas_ops_web.dart`.

/// Configures (or reuses) a web canvas `GPUCanvasContext` against [device].
/// Returns the opaque context object. Returns the input [context] unchanged
/// on non-web platforms.
Object? webConfigureCanvas(
  Object? context,
  GpuDevice device,
  Object canvas,
  GpuTextureFormat format,
) => context;

/// Acquires a texture view from a web canvas context. Returns a mock view on
/// non-web platforms.
GpuTextureView webAcquireTextureView(Object? context) => MockGpuTextureView();

/// Unconfigures and releases a web canvas context. No-op on non-web
/// platforms.
void webUnconfigureCanvas(Object? context) {}
