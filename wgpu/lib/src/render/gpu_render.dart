import 'package:gpux/gpux.dart';
import 'package:reactor_core/reactor_core.dart';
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

      // 1. Determine clear parameters from gathered commands
      GpuColor clearColor = const GpuColor(0, 0, 0, 1);
      GpuLoadOp loadOp = GpuLoadOp.load;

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
      device.queue.onSubmittedWorkDone().then((_) {
        frame.present();
      });

      return null;
    }, [
      device,
      frame.colorView != null,
      frame.width,
      frame.height,
      commandList,
    ]);

    return null;
  }
}
