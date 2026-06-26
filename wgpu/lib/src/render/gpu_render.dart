import 'package:reactor_core/reactor_core.dart';
import 'gpu_command.dart';
import 'gpu_render_job.dart';

/// A component that gathers all [GpuCommand] elements yielded by its children
/// and yields them upwards as a single [GpuRenderJob].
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
          Yeet<GpuRenderJob>(
            value: GpuRenderJob(commandList: GpuCommandList(commands)),
          ),
        ],
      ),
    ];
  }
}
