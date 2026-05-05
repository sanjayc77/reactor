/// Strategy for managing the lifecycle of a cached image.
abstract class EvictionPolicy {
  /// Called when the image is acquired.
  void acquire();

  /// Called when the image is released.
  void release();

  /// Whether the image should be evicted from the cache now.
  bool get shouldEvict;

  /// Whether the image is currently being used by at least one consumer.
  bool get isReferenced;
}

/// Evicts the image immediately when the reference count reaches zero.
class EvictionPolicyImmediate extends EvictionPolicy {
  int _refCount = 0;

  @override
  void acquire() => _refCount++;

  @override
  void release() => _refCount--;

  @override
  bool get shouldEvict => _refCount <= 0;

  @override
  bool get isReferenced => _refCount > 0;
}
