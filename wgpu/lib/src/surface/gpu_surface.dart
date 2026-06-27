import 'package:gpux/gpux.dart';
import 'package:reactor_core/reactor_core.dart';
import '../device_provider.dart';
import '../platform/platform.dart';
import '../render/gpu_command.dart';
import '../render/gpu_render_job.dart';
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
    final device = useGpuDevice();
    final resolvedFormat = format ?? Gpu().preferredCanvasFormat;

    // 1. Synchronous Configuration: If the configuration parameters change,
    //    reconfigure the target.
    final lastConfigRef = useRef<Object?>(null);
    final currentConfig = (device, resolvedFormat, width, height, target);

    final colorViewRef = useRef<GpuTextureView?>(null);

    if (lastConfigRef.value != currentConfig) {
      target.configure(
        device: device,
        format: resolvedFormat,
        width: width,
        height: height,
      );
      lastConfigRef.value = currentConfig;
      // Clear the cached view so we acquire a new one for the new configuration
      colorViewRef.value = null;
    }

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
    //    We rebuild this synchronously using direct width and height props
    //    to keep the depth buffer aligned with the swapchain.
    final depthView = useResource<GpuTextureView?>(
      (onDispose) {
        if (depthStencilFormat == null) return null;

        final texture = device.createTexture(
          width: width,
          height: height,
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
      [device, width, height, depthStencilFormat],
      'GpuSurface:depthView',
    );

    // 4. Build the present callback: present the rendered frame and clear
    //    the cached back-buffer view (so the next tick acquires a fresh one).
    final present = useCallback(
      () {
        target.present();
        colorViewRef.value = null;
      },
      [target],
      'GpuSurface:present',
    );

    // 5. Provide the surface frame downstream and gather render jobs.
    //    The colorView is resolved lazily on demand.
    final frame = SurfaceFrame(
      width: width,
      height: height,
      pixelRatio: pixelRatio,
      format: resolvedFormat,
      backgroundColor: backgroundColor,
      colorView: () {
        return colorViewRef.value ??= target.acquireTextureView();
      },
      depthView: depthView,
      present: present,
    );

    return [
      ContextProvider<SurfaceFrame?>(
        context: surfaceFrameContext,
        value: frame,
        child: Gather<GpuRenderJob>(
          children: [child],
          then: (jobs) => [
            _GpuSurfacePresenter(
              target: target,
              jobs: jobs,
              width: width,
              height: height,
            ),
          ],
        ),
      ),
    ];
  }
}

/// The private presenter component responsible for compiling, executing,
/// and presenting all gathered GPU render jobs.
class _GpuSurfacePresenter extends Component {
  final GpuSurfaceTarget target;
  final List<GpuRenderJob> jobs;
  final int width;
  final int height;

  const _GpuSurfacePresenter({
    required this.target,
    required this.jobs,
    required this.width,
    required this.height,
  });

  @override
  get props => (target, jobs, width, height);

  @override
  Iterable<Component>? render() {
    final device = useGpuDevice();
    final frame = useSurfaceFrame();

    useEffect(() {
      if (target is MockSurfaceTarget) {
        frame.present();
        return null;
      }

      final colorView = frame.colorView;
      if (colorView == null || colorView.isDisposed) return null;

      // 1. Determine clear parameters from gathered commands or background
      // color.
      GpuColor clearColor = frame.backgroundColor ?? const GpuColor(0, 0, 0, 1);
      GpuLoadOp loadOp = frame.backgroundColor != null
          ? GpuLoadOp.clear
          : GpuLoadOp.load;

      for (final job in jobs) {
        for (final cmd in job.commandList.commands) {
          if (cmd is GpuClearCommand) {
            clearColor = cmd.color;
            loadOp = GpuLoadOp.clear;
            break; // Use first clear command
          }
        }
      }

      // 2. Begin rendering and execute commands
      final encoder = device.createCommandEncoder(label: 'GpuRender Encoder');
      final renderPass = encoder.beginRenderPass(
        colorAttachments: [
          GpuColorAttachment(
            view: colorView,
            loadOp: loadOp,
            storeOp: GpuStoreOp.store,
            clearValue: clearColor,
          ),
        ],
      );

      for (final job in jobs) {
        for (final cmd in job.commandList.commands) {
          if (cmd is! GpuClearCommand) {
            cmd.execute(renderPass);
          }
        }
      }

      renderPass.end();
      device.queue.submit([encoder.finish()]);

      // 3. Wait for the GPU to finish execution before presenting!
      var cancelled = false;
      device.queue.onSubmittedWorkDone().then((_) {
        if (cancelled) return;
        frame.present();
      });

      return () => cancelled = true;
    }, [device, frame.colorView, frame.width, frame.height, jobs]);

    return null;
  }
}
