import 'package:wgpu/wgpu.dart' show WgpuResource;

/// Native FFI implementation for checking if a GPU resource is disposed.
bool isResourceDisposed(Object? resource) {
  if (resource is WgpuResource) {
    return resource.isDisposed;
  }
  return false;
}
