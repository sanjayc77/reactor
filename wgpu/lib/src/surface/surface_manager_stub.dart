import 'package:gpux/gpux.dart';
import 'surface_context.dart';
import 'surface_manager_interface.dart';

/// A mock texture view returned by the stub manager.
class FakeGpuTextureView implements GpuTextureView {
  @override
  String label = 'FakeGpuTextureView';
}

/// Fallback or mock manager used on unsupported platforms
/// or during headless testing.
class StubGpuSurfaceManager implements GpuSurfaceManager {
  @override
  void configure({
    required GpuDevice device,
    required GpuTextureFormat format,
    required int width,
    required int height,
    required GpuSurfaceTarget target,
  }) {
    // No-op stub configuration.
  }

  @override
  GpuTextureView getCurrentTextureView() {
    return FakeGpuTextureView();
  }

  @override
  void present() {
    // No-op presentation.
  }

  @override
  void dispose() {
    // No-op cleanup.
  }
}

/// Creates a platform-appropriate surface manager (stub fallback).
GpuSurfaceManager createSurfaceManager() => StubGpuSurfaceManager();
