import 'package:gpux/gpux.dart';

/// Base class for all GPU commands yielded bottom-up.
abstract class GpuCommand {
  /// Constructor for a [GpuCommand].
  const GpuCommand();

  /// Executes the WebGPU commands on the active render pass.
  void execute(GpuRenderPassEncoder passEncoder);
}

/// A wrapper for list of commands with deep-equality comparison.
class GpuCommandList {
  /// The list of commands.
  final List<GpuCommand> commands;

  /// Constructor for a [GpuCommandList].
  const GpuCommandList(this.commands);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! GpuCommandList) return false;
    if (commands.length != other.commands.length) return false;
    for (int i = 0; i < commands.length; i++) {
      if (commands[i] != other.commands[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(commands);
}

/// Command to clear the swapchain back-buffer.
class GpuClearCommand extends GpuCommand {
  /// The color to clear the back-buffer to.
  final GpuColor color;

  /// Constructor for a [GpuClearCommand].
  const GpuClearCommand(this.color);

  @override
  void execute(GpuRenderPassEncoder passEncoder) {
    // Clear is handled when beginning the render pass,
    // so this is a no-op during execution.
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GpuClearCommand && color == other.color;

  @override
  int get hashCode => color.hashCode;
}
