import 'package:gpux/gpux.dart';

/// A mock texture view returned by [MockSurfaceTarget] or when a platform
/// fallback is active.
class MockGpuTextureView implements GpuTextureView {
  @override
  String label = 'MockGpuTextureView';
}
