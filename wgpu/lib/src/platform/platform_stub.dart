import 'gpu_platform.dart';

/// Instantiates the fallback stub platform.
GpuPlatform getGpuPlatform() => StubGpuPlatform();

/// A fallback/stub platform configuration.
class StubGpuPlatform extends GpuPlatform {}
