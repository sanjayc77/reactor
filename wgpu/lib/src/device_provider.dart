import 'package:gpux/gpux.dart';
import 'package:reactor_core/reactor_core.dart';

/// Internal context holding the initialized [GpuDevice].
final gpuDeviceContext = createContext<GpuDevice?>(null, 'gpuDeviceContext');

/// A hook to retrieve the current [GpuDevice] from the context.
/// Throws a [StateError] if called outside of a [GPUDeviceProvider].
GpuDevice useGPUDevice() {
  final device = useContext(gpuDeviceContext);
  if (device == null) {
    throw StateError('useGPUDevice must be called within a GPUDeviceProvider.');
  }
  return device;
}

/// A component that asynchronously requests a [GpuDevice] and provides it
/// to its subtree via context.
/// 
/// This component delegates platform-specific loading and error rendering
/// to the application via the [loading] and [errorBuilder] properties.
class GPUDeviceProvider extends Component {
  /// The component tree to render once the device is successfully initialized.
  final Component child;

  /// An optional platform-specific fallback component to display while the
  /// device is initializing (e.g., a spinning indicator).
  final Component? loading;

  /// An optional builder to customize the error UI if device
  /// initialization fails.
  final Component Function(Object error)? errorBuilder;

  /// Optional options to customize the adapter request.
  final GpuRequestAdapterOptions? adapterOptions;

  /// Optional options to customize the device descriptor.
  final GpuDeviceDescriptor? deviceDescriptor;

  /// An optional GPU instance to use (primarily for unit testing and mocking).
  final GpuInstance? gpu;

  /// Creates a [GPUDeviceProvider] component.
  const GPUDeviceProvider({
    super.key,
    required this.child,
    this.loading,
    this.errorBuilder,
    this.adapterOptions,
    this.deviceDescriptor,
    this.gpu,
  });

  @override
  Record? get props => (
        child,
        loading,
        errorBuilder,
        adapterOptions,
        deviceDescriptor,
        gpu,
      );

  @override
  Iterable<Component>? render() {
    // Asynchronously request the adapter and device.
    // Updates only when options or gpu instance references change.
    final asyncDevice = useAsync(() async {
      final gpuInstance = gpu ?? Gpu();
      final adapter = await gpuInstance.requestAdapter(
        adapterOptions ?? const GpuRequestAdapterOptions(),
      );
      return await adapter.requestDevice(
        deviceDescriptor ?? const GpuDeviceDescriptor(),
      );
    }, [
      adapterOptions,
      deviceDescriptor,
      gpu
    ], 'GPUDeviceProvider:asyncDevice');

    return switch (asyncDevice) {
      AsyncLoading() => loading,
      AsyncError(:final error) => errorBuilder?.call(error),
      AsyncData(:final data) => ContextProvider<GpuDevice?>(
          context: gpuDeviceContext,
          value: data,
          child: child,
        ),
    };
  }
}

