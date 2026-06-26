import 'package:gpux/gpux.dart';
import 'package:reactor_core/reactor_core.dart';
import '../device_provider.dart';
import 'surface_frame.dart';
import 'surface_target.dart';

/// A component that configures a drawing surface (swapchain) and provides
/// its per-frame metadata and texture attachments to its child subtree.
///
/// [GpuSurface] borrows the supplied [target] for the lifetime of the
/// component: it calls [GpuSurfaceTarget.configure] when the device, format,
/// or dimensions change, acquires a back-buffer texture view per frame, and
/// calls [GpuSurfaceTarget.dispose] when the target instance is replaced or
/// the surface unmounts. Targets must therefore only release resources they
/// themselves create.
class GpuSurface extends Component {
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

  /// The platform-specific surface target (swapchain operator).
  final GpuSurfaceTarget target;

  /// Creates a [GpuSurface] drawing area with the specified [target].
  const GpuSurface({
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

    // 1. Configure (or resize) the surface target when the device, format,
    //    dimensions, or target instance change. Acquire the initial color
    //    view immediately so the first frame is renderable.
    final (colorView, setColorView) = useState<GpuTextureView?>(
      null,
      'GpuSurface:colorView',
    );
    final (surfaceSize, setSurfaceSize) = useState<(int, int)>((
      width,
      height,
    ), 'GpuSurface:surfaceSize');
    final (configVersion, setConfigVersion) = useState(
      0,
      'GpuSurface:configVersion',
    );

    useEffect(
      () {
        target.configure(
          device: device,
          format: resolvedFormat,
          width: width,
          height: height,
        );
        setColorView(target.acquireTextureView());
        setSurfaceSize((width, height));
        setConfigVersion(configVersion + 1);
        return null;
      },
      [device, resolvedFormat, width, height, target],
      'GpuSurface:configure',
    );

    // 2. Release the target's swapchain resources when it is replaced or
    //    unmounted. Borrowed-ownership contract: only target-owned resources
    //    are released.
    useEffect(
      () {
        return () => target.dispose();
      },
      [target],
      'GpuSurface:dispose',
    );

    // 3. Manage the depth-stencil texture resource cross-platform.
    final depthView = useResource<GpuTextureView?>(
      (onDispose) {
        if (depthStencilFormat == null) return null;

        final texture = device.createTexture(
          width: surfaceSize.$1,
          height: surfaceSize.$2,
          format: depthStencilFormat!,
          usage: GpuTextureUsage.renderAttachment,
          label: 'GpuSurface Depth Texture',
        );
        final view = texture.createView(label: 'GpuSurface Depth View');

        onDispose(() {
          texture.destroy();
        });
        return view;
      },
      [device, surfaceSize.$1, surfaceSize.$2, depthStencilFormat],
      'GpuSurface:depthView',
    );

    // 4. Build the present callback: present the rendered frame and acquire
    //    the next back-buffer view.
    final present = useCallback(
      () {
        target.present();
        setColorView(target.acquireTextureView());
        setConfigVersion(configVersion + 1);
      },
      [target, configVersion],
      'GpuSurface:present',
    );

    // 5. Provide the surface frame downstream.
    final frame = SurfaceFrame(
      width: surfaceSize.$1,
      height: surfaceSize.$2,
      pixelRatio: pixelRatio,
      format: resolvedFormat,
      backgroundColor: backgroundColor,
      colorView: colorView,
      depthView: depthView,
      present: present,
    );

    return [
      ContextProvider<SurfaceFrame?>(
        context: surfaceFrameContext,
        value: frame,
        child: child,
      ),
    ];
  }
}
