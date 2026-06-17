import 'package:gpux/gpux.dart';
import 'package:reactor_core/reactor_core.dart';
import '../device_provider.dart';
import 'surface_context.dart';
import 'surface_manager.dart';

/// A component that configures a drawing surface (swapchain) and provides
/// its metadata and texture attachments to its child subtree.
class GPUSurface extends Component {
  /// The component subtree to render.
  final Component child;

  /// The surface width in physical pixels.
  final int width;

  /// The surface height in physical pixels.
  final int height;

  /// The pixel ratio (for scaling UI layout).
  final double pixelRatio;

  /// The target format of the color attachment. If null, defaults to
  /// the preferred format of the system.
  final GpuTextureFormat? format;

  /// The format of the depth-stencil texture.
  /// If null, depth testing is disabled (no resources are allocated).
  final GpuTextureFormat? depthStencilFormat;

  /// The background clear color.
  final GpuColor? backgroundColor;

  /// The platform-specific surface target representation.
  final GpuSurfaceTarget target;

  /// Creates a [GPUSurface] drawing area with the specified [target].
  const GPUSurface({
    super.key,
    required this.child,
    required this.width,
    required this.height,
    required this.target,
    this.pixelRatio = 1.0,
    this.format,
    this.depthStencilFormat,
    this.backgroundColor,
  });

  @override
  Record? get props => (
    child,
    width,
    height,
    pixelRatio,
    format,
    depthStencilFormat,
    backgroundColor,
    target,
  );

  @override
  Iterable<Component>? render() {
    final device = useGPUDevice();
    final resolvedFormat = format ?? Gpu().preferredCanvasFormat;

    // 1. Manage the platform-specific GpuSurfaceManager lifecycle
    final manager = useResource<GpuSurfaceManager>(
      (onDispose) {
        final mgr = createSurfaceManager();
        onDispose(() => mgr.dispose());
        return mgr;
      },
      [],
      'GPUSurface:manager',
    );

    // 2. Statefully track the current frame's swapchain color attachment view
    final (colorView, setColorView) = useState<GpuTextureView?>(
      null,
      'GPUSurface:colorView',
    );

    // 3. Configure the manager when device, format, dimensions,
    // or target changes.
    useEffect(
      () {
        manager.configure(
          device: device,
          format: resolvedFormat,
          width: width,
          height: height,
          target: target,
        );
        // Acquire initial texture view immediately
        setColorView(manager.getCurrentTextureView());
        return null;
      },
      [device, resolvedFormat, width, height, target],
      'GPUSurface:configure',
    );

    // 4. Manage the depth-stencil texture resource cross-platform
    final depthView = useResource<GpuTextureView?>(
      (onDispose) {
        if (depthStencilFormat == null) return null;

        final texture = device.createTexture(
          width: width,
          height: height,
          format: depthStencilFormat!,
          usage: GpuTextureUsage.renderAttachment,
          label: 'GPUSurface Depth Texture',
        );
        final view = texture.createView(label: 'GPUSurface Depth View');

        onDispose(() {
          texture.destroy();
        });
        return view;
      },
      [device, width, height, depthStencilFormat],
      'GPUSurface:depthView',
    );

    // 5. Build swap callback to acquire next texture view and present the frame
    final swap = useCallback(
      () {
        // Present current frame
        manager.present();
        // Acquire next frame
        setColorView(manager.getCurrentTextureView());
      },
      [manager],
      'GPUSurface:swap',
    );

    // 6. Provide the surface context downstream
    final surfaceContext = GpuSurfaceContext(
      width: width,
      height: height,
      pixelRatio: pixelRatio,
      format: resolvedFormat,
      colorView: colorView,
      depthView: depthView,
      swap: swap,
    );

    return [
      ContextProvider<GpuSurfaceContext?>(
        context: gpuSurfaceContext,
        value: surfaceContext,
        child: child,
      ),
    ];
  }
}
