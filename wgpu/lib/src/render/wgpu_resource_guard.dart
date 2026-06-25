/// Web/fallback stub for checking if a GPU resource is disposed.
///
/// Since WebGPU resources do not have an FFI `WgpuResource` representation,
/// this is a no-op that always returns false.
bool isResourceDisposed(Object? resource) => false;
