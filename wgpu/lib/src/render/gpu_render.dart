import 'package:gpux/gpux.dart';
import 'package:reactor_core/reactor_core.dart';
import 'wgpu_resource_guard.dart'
    if (dart.library.io) 'wgpu_resource_guard_native.dart';
import '../device_provider.dart';
import '../surface/surface_frame.dart';
import 'gpu_command.dart';

/// A component that gathers all [GpuCommand] elements yielded by its children
/// and executes them sequentially.
class GpuRender extends Component {
  /// The children components to render and gather commands from.
  final Component child;

  /// Constructor for a [GpuRender] component.
  const GpuRender({super.key, required this.child});

  @override
  get props => (child,);

  @override
  Iterable<Component>? render() {
    return [
      Gather<GpuCommand>(
        children: [child],
        then: (commands) => [
          _GpuExecutor(commandList: GpuCommandList(commands)),
        ],
      ),
    ];
  }
}

class _GpuExecutor extends Component {
  final GpuCommandList commandList;

  const _GpuExecutor({required this.commandList});

  @override
  get props => (commandList,);

  @override
  Iterable<Component>? render() {
    final device = useGPUDevice();
    final frame = useSurfaceFrame();

    useEffect(() {
      final colorView = frame.colorView;
      if (colorView == null) return null;

      // Guard against a disposed back-buffer view. On resize, `WgpuSurface`
      // disposes its cached view synchronously; if this effect re-runs before
      // `GpuSurface` has refreshed the `SurfaceFrame` (or if a stale
      // completion disposed it), `beginRenderPass` would throw. WebGPU views
      // are not `WgpuResource`, so the guard is a no-op there.
      if (isResourceDisposed(colorView)) return null;

      // 1. Determine clear parameters from gathered commands or background color
      GpuColor clearColor = frame.backgroundColor ?? const GpuColor(0, 0, 0, 1);
      GpuLoadOp loadOp = frame.backgroundColor != null
          ? GpuLoadOp.clear
          : GpuLoadOp.load;

      for (final cmd in commandList.commands) {
        if (cmd is GpuClearCommand) {
          clearColor = cmd.color;
          loadOp = GpuLoadOp.clear;
          break; // Use first clear command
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

      for (final cmd in commandList.commands) {
        if (cmd is! GpuClearCommand) {
          cmd.execute(renderPass);
        }
      }

      renderPass.end();
      device.queue.submit([encoder.finish()]);

      // Wait for the GPU to finish execution before presenting!
      //
      // The completion fires asynchronously and may land after this effect has
      // been superseded (a newer colorView / command list / surface size
      // produced a new effect). Cancellation is driven by reactor's effect
      // lifecycle (cleanup runs before the next effect), so a stale
      // completion can never present-and-dispose a back-buffer view that a
      // later submitted render pass is still rendering into.
      var cancelled = false;
      device.queue.onSubmittedWorkDone().then((_) {
        if (cancelled) return;
        frame.present();
      });

      return () => cancelled = true;
    }, [device, frame.colorView, frame.width, frame.height, commandList]);

    return null;
  }
}
