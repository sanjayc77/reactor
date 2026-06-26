import 'package:gpux/gpux.dart';

import 'platform_stub.dart'
    if (dart.library.io) 'native/platform_native.dart'
    if (dart.library.js_interop) 'web/platform_web.dart';

export 'mock_gpu_texture_view.dart';
export 'gpu_platform.dart' show GpuPlatform;

/// Global platform instance resolved for the active compilation target.
final gpuPlatform = getGpuPlatform();

/// Extension to check if a texture view has been disposed.
extension GpuTextureViewExtension on GpuTextureView {
  /// Whether the underlying GPU resource has been disposed.
  bool get isDisposed => gpuPlatform.isTextureViewDisposed(this);
}
