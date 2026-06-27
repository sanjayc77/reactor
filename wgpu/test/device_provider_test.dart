import 'dart:async';
import 'package:gpux/gpux.dart';
import 'package:reactor_core/reactor_core.dart';
import 'package:reactor_wgpu/reactor_wgpu.dart';
import 'package:test/test.dart';

class FakeGpuDevice implements GpuDevice {
  @override
  Set<GpuFeatureName> get features => {};

  @override
  GpuLimits get limits => GpuLimits();

  @override
  GpuAdapterInfo get adapterInfo => GpuAdapterInfo();

  @override
  GpuQueue get queue => throw UnimplementedError();

  @override
  GpuBuffer createBuffer({
    required int size,
    required GpuBufferUsageFlags usage,
    bool mappedAtCreation = false,
    String label = '',
  }) => throw UnimplementedError();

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
  }) => throw UnimplementedError();

  @override
  GpuSampler createSampler({
    GpuAddressMode addressModeU = GpuAddressMode.clampToEdge,
    GpuAddressMode addressModeV = GpuAddressMode.clampToEdge,
    GpuAddressMode addressModeW = GpuAddressMode.clampToEdge,
    GpuFilterMode magFilter = GpuFilterMode.nearest,
    GpuFilterMode minFilter = GpuFilterMode.nearest,
    GpuMipmapFilterMode mipmapFilter = GpuMipmapFilterMode.nearest,
    double lodMinClamp = 0.0,
    double lodMaxClamp = 32.0,
    int maxAnisotropy = 1,
    GpuCompareFunction? compare,
    String label = '',
  }) => throw UnimplementedError();

  @override
  GpuShaderModule createShaderModule(String wgslSource, {String label = ''}) =>
      throw UnimplementedError();

  @override
  GpuCommandEncoder createCommandEncoder({String label = ''}) =>
      throw UnimplementedError();

  @override
  GpuQuerySet createQuerySet({
    required GpuQueryType type,
    required int count,
    String label = '',
  }) => throw UnimplementedError();

  @override
  GpuBindGroupLayout createBindGroupLayout(
    List<GpuBindGroupLayoutEntry> entries, {
    String label = '',
  }) => throw UnimplementedError();

  @override
  GpuBindGroup createBindGroup({
    required GpuBindGroupLayout layout,
    required List<GpuBindGroupEntry> entries,
    String label = '',
  }) => throw UnimplementedError();

  @override
  GpuPipelineLayout createPipelineLayout(
    List<GpuBindGroupLayout?> layouts, {
    String label = '',
  }) => throw UnimplementedError();

  @override
  GpuComputePipeline createComputePipeline({
    required GpuShaderModule module,
    String? entryPoint,
    Map<String, double> constants = const {},
    required GpuPipelineLayout? layout,
    String label = '',
  }) => throw UnimplementedError();

  @override
  GpuRenderPipeline createRenderPipeline(
    GpuRenderPipelineDescriptor descriptor,
  ) => throw UnimplementedError();

  @override
  Future<GpuComputePipeline> createComputePipelineAsync({
    required GpuShaderModule module,
    String? entryPoint,
    Map<String, double> constants = const {},
    required GpuPipelineLayout? layout,
    String label = '',
  }) => throw UnimplementedError();

  @override
  GpuRenderBundleEncoder createRenderBundleEncoder(
    GpuRenderBundleEncoderDescriptor descriptor,
  ) => throw UnimplementedError();

  @override
  Future<GpuRenderPipeline> createRenderPipelineAsync(
    GpuRenderPipelineDescriptor descriptor,
  ) => throw UnimplementedError();

  @override
  Future<GpuDeviceLostInfo> get lost => Completer<GpuDeviceLostInfo>().future;

  @override
  void pushErrorScope(GpuErrorFilter filter) {}

  @override
  Future<GpuError?> popErrorScope() async => null;

  @override
  Stream<GpuError> get onUncapturedError => const Stream.empty();

  @override
  void destroy() {}
}

class FakeGpuAdapter implements GpuAdapter {
  final GpuDevice? device;
  final Object? error;

  FakeGpuAdapter({this.device, this.error});

  @override
  Set<GpuFeatureName> get features => {};

  @override
  GpuLimits get limits => GpuLimits();

  @override
  GpuAdapterInfo get info => GpuAdapterInfo();

  @override
  Future<GpuDevice> requestDevice([
    GpuDeviceDescriptor descriptor = const GpuDeviceDescriptor(),
  ]) async {
    await Future.delayed(const Duration(milliseconds: 5));
    if (error != null) {
      throw error!;
    }
    return device!;
  }
}

class FakeGpuInstance implements GpuInstance {
  final GpuAdapter? adapter;
  final Object? error;

  FakeGpuInstance({this.adapter, this.error});

  @override
  GpuTextureFormat get preferredCanvasFormat => GpuTextureFormat.rgba8Unorm;

  @override
  Set<GpuWgslLanguageFeatureName> get wgslLanguageFeatures => {};

  @override
  Future<GpuAdapter> requestAdapter([
    GpuRequestAdapterOptions options = const GpuRequestAdapterOptions(),
  ]) async {
    await Future.delayed(const Duration(milliseconds: 5));
    if (error != null) {
      throw error!;
    }
    return adapter!;
  }
}

class TextComponent extends Component {
  final String text;
  const TextComponent(this.text, {super.key});

  @override
  Iterable<Component>? render() => null;
}

class ConsumerComponent extends Component {
  final void Function(GpuDevice device) onDeviceReady;
  const ConsumerComponent({required this.onDeviceReady, super.key});

  @override
  Iterable<Component>? render() {
    final device = useGpuDevice();
    onDeviceReady(device);
    return null;
  }
}

void main() {
  test(
    'GPUDeviceProvider renders loading state and then child once resolved',
    () async {
      final expectedDevice = FakeGpuDevice();
      final adapter = FakeGpuAdapter(device: expectedDevice);
      final gpu = FakeGpuInstance(adapter: adapter);

      GpuDevice? resolvedDevice;
      bool isUpdateRequested = false;

      final provider = GpuDeviceProvider(
        gpu: gpu,
        loading: const TextComponent('Loading GPU', key: 'loading-key'),
        child: ConsumerComponent(
          key: 'consumer-key',
          onDeviceReady: (device) {
            resolvedDevice = device;
          },
        ),
      );

      final reconciler = Reconciler(provider, (_) {
        isUpdateRequested = true;
      });

      // 1. Initial Render: Should show loading screen
      reconciler.reconcile();

      final loadingFiber = findComponentWithKey(
        reconciler.rootFiber,
        'loading-key',
      );
      expect(loadingFiber, isNotNull);
      expect(
        (loadingFiber!.component as TextComponent).text,
        equals('Loading GPU'),
      );
      expect(resolvedDevice, isNull);

      // 2. Wait for async device request to resolve
      isUpdateRequested = false;
      await Future.delayed(const Duration(milliseconds: 20));
      expect(isUpdateRequested, isTrue);

      // 3. Reconcile/render with resolved device
      reconciler.reconcile();

      // The loading fiber should be gone, and consumer should be rendered
      final postLoadingFiber = findComponentWithKey(
        reconciler.rootFiber,
        'loading-key',
      );
      expect(postLoadingFiber, isNull);

      final consumerFiber = findComponentWithKey(
        reconciler.rootFiber,
        'consumer-key',
      );
      expect(consumerFiber, isNotNull);
      expect(resolvedDevice, same(expectedDevice));
    },
  );

  test(
    'GPUDeviceProvider renders error fallback when async request fails',
    () async {
      final gpu = FakeGpuInstance(error: 'Failed to request adapter');

      final provider = GpuDeviceProvider(
        gpu: gpu,
        loading: const TextComponent('Loading GPU', key: 'loading-key'),
        errorBuilder: (error) =>
            TextComponent('Error: $error', key: 'error-key'),
        child: ConsumerComponent(key: 'consumer-key', onDeviceReady: (_) {}),
      );

      bool isUpdateRequested = false;
      final reconciler = Reconciler(provider, (_) {
        isUpdateRequested = true;
      });

      // 1. Initial Render: Should show loading
      reconciler.reconcile();
      expect(
        findComponentWithKey(reconciler.rootFiber, 'loading-key'),
        isNotNull,
      );

      // 2. Wait for failure
      await Future.delayed(const Duration(milliseconds: 20));
      expect(isUpdateRequested, isTrue);

      // 3. Reconcile
      reconciler.reconcile();

      // Should show error and not show loading or consumer
      expect(findComponentWithKey(reconciler.rootFiber, 'loading-key'), isNull);
      expect(
        findComponentWithKey(reconciler.rootFiber, 'consumer-key'),
        isNull,
      );

      final errorFiber = findComponentWithKey(
        reconciler.rootFiber,
        'error-key',
      );
      expect(errorFiber, isNotNull);
      expect(
        (errorFiber!.component as TextComponent).text,
        contains('Failed to request adapter'),
      );
    },
  );

  test('useGPUDevice throws StateError when called outside provider', () {
    final consumer = ConsumerComponent(onDeviceReady: (_) {});
    final reconciler = Reconciler(consumer, (_) {});

    expect(() => reconciler.reconcile(), throwsStateError);
  });
}
