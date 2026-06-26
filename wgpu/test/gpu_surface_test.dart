import 'dart:async';
import 'package:gpux/gpux.dart';
import 'package:reactor_core/reactor_core.dart';
import 'package:reactor_wgpu/reactor_wgpu.dart';
import 'package:test/test.dart';
import 'device_provider_test.dart';

// Mock texture class to track creation/destruction
class FakeGpuTexture implements GpuTexture {
  @override
  final int width;
  @override
  final int height;
  @override
  final GpuTextureFormat format;

  bool isDestroyed = false;

  FakeGpuTexture({
    required this.width,
    required this.height,
    required this.format,
  });

  @override
  GpuTextureView createView({
    GpuTextureFormat? format,
    GpuTextureViewDimension? dimension,
    GpuTextureUsageFlags? usage,
    int baseMipLevel = 0,
    int? mipLevelCount,
    int baseArrayLayer = 0,
    int? arrayLayerCount,
    GpuTextureAspect aspect = GpuTextureAspect.all,
    String swizzle = 'rgba',
    String label = '',
  }) {
    return FakeGpuTextureView()..label = label;
  }

  @override
  void destroy() {
    isDestroyed = true;
  }

  @override
  int get depthOrArrayLayers => 1;

  @override
  GpuTextureDimension get dimension => GpuTextureDimension.d2;

  @override
  String label = '';

  @override
  int get mipLevelCount => 1;

  @override
  int get sampleCount => 1;

  @override
  GpuTextureViewDimension get textureBindingViewDimension =>
      GpuTextureViewDimension.d2;

  @override
  int get usage => 0;
}

class FakeGpuTextureView implements GpuTextureView {
  @override
  String label = '';
}

// Custom fake device supporting texture creation for depth buffer testing
class FakeGpuDeviceWithTexture extends FakeGpuDevice {
  FakeGpuTexture? lastCreatedTexture;

  @override
  GpuTexture createTexture({
    required int width,
    int height = 1,
    int depthOrArrayLayers = 1,
    int mipLevelCount = 1,
    int sampleCount = 1,
    GpuTextureDimension dimension = GpuTextureDimension.d2,
    required GpuTextureFormat format,
    required GpuTextureUsageFlags usage,
    List<GpuTextureFormat> viewFormats = const [],
    GpuTextureViewDimension? textureBindingViewDimension,
    String label = '',
  }) {
    final texture = FakeGpuTexture(
      width: width,
      height: height,
      format: format,
    );
    lastCreatedTexture = texture;
    return texture;
  }
}

class SurfaceConsumer extends Component {
  final void Function(SurfaceFrame frame) onContextReady;
  const SurfaceConsumer({required this.onContextReady, super.key});

  @override
  Iterable<Component>? render() {
    final frame = useSurfaceFrame();
    onContextReady(frame);
    return null;
  }
}

void main() {
  test(
    'GpuSurface resolves, provides context and allocates depth texture',
    () async {
      final device = FakeGpuDeviceWithTexture();
      final adapter = FakeGpuAdapter(device: device);
      final gpu = FakeGpuInstance(adapter: adapter);

      SurfaceFrame? resolvedContext;

      final provider = GPUDeviceProvider(
        gpu: gpu,
        child: GpuSurface(
          width: 800,
          height: 600,
          pixelRatio: 2.0,
          format: GpuTextureFormat.rgba8Unorm,
          depthStencilFormat: GpuTextureFormat.depth24PlusStencil8,
          backgroundColor: const GpuColor(0.1, 0.2, 0.3, 0.4),
          target: const MockSurfaceTarget('fake_js_canvas_element'),
          child: SurfaceConsumer(
            key: 'consumer-key',
            onContextReady: (frame) {
              resolvedContext = frame;
            },
          ),
        ),
      );

      final reconciler = Reconciler(provider, (_) {});

      // 1. Initial reconcile: GPUDeviceProvider is in loading state
      reconciler.reconcile();
      expect(resolvedContext, isNull);

      // 2. Wait for device resolution
      await Future.delayed(const Duration(milliseconds: 20));
      reconciler.reconcile();

      // 3. Confirm context is provided downstream
      expect(resolvedContext, isNotNull);
      expect(resolvedContext!.width, equals(800));
      expect(resolvedContext!.height, equals(600));
      expect(resolvedContext!.pixelRatio, equals(2.0));
      expect(resolvedContext!.format, equals(GpuTextureFormat.rgba8Unorm));
      expect(
        resolvedContext!.backgroundColor,
        equals(const GpuColor(0.1, 0.2, 0.3, 0.4)),
      );

      // Confirm colorView matches mock texture view from the mock target
      expect(resolvedContext!.colorView, isNotNull);
      expect(resolvedContext!.colorView!.label, contains('MockGpuTextureView'));

      // Confirm depth texture is statefully allocated
      expect(device.lastCreatedTexture, isNotNull);
      expect(device.lastCreatedTexture!.width, equals(800));
      expect(device.lastCreatedTexture!.height, equals(600));
      expect(
        device.lastCreatedTexture!.format,
        equals(GpuTextureFormat.depth24PlusStencil8),
      );
      expect(resolvedContext!.depthView, isNotNull);
      expect(
        resolvedContext!.depthView!.label,
        contains('GpuSurface Depth View'),
      );

      // 4. Trigger present and ensure it runs without throwing
      expect(() => resolvedContext!.present(), returnsNormally);
    },
  );

  test('useSurfaceFrame throws StateError when called outside tree', () {
    final consumer = SurfaceConsumer(onContextReady: (_) {});
    final reconciler = Reconciler(consumer, (_) {});
    expect(() => reconciler.reconcile(), throwsStateError);
  });
}
