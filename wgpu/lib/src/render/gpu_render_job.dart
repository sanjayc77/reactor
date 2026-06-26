import 'gpu_command.dart';

/// A value-comparable job representing a sequence of GPU commands to execute.
class GpuRenderJob {
  /// The list of commands compiled for this job.
  final GpuCommandList commandList;

  /// Constructor for a [GpuRenderJob].
  const GpuRenderJob({required this.commandList});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GpuRenderJob && commandList == other.commandList;

  @override
  int get hashCode => commandList.hashCode;
}
