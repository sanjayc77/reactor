import 'package:gpux/gpux.dart';
import 'package:reactor_core/reactor_core.dart';
import 'gpu_command.dart';

/// A component that clears the screen color attachment to a solid color.
class GPUClear extends Component {
  /// The color to clear the screen color attachment to.
  final GpuColor color;

  /// Constructor for a [GPUClear] component.
  const GPUClear({super.key, required this.color});

  @override
  get props => (color,);

  @override
  Iterable<Component>? render() {
    return [
      Yeet<GpuCommand>(
        value: GpuClearCommand(color),
      ),
    ];
  }
}
