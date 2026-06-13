import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:meta/meta.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'eviction_policy.dart';
import 'asset_loader.dart';

typedef VoidCallback = void Function();

/// Context for accessing the [ImageCache].
final imageCacheContext = createContext<ImageCache?>(null, 'ImageCache');

/// A central manager for image handles and their lifecycles.
class ImageCache {
  final AssetLoader assetLoader;

  @internal
  ImageCache(this.assetLoader);

  final Map<String, _CachedImage> _entries = {};

  /// A factory that creates a new [EvictionPolicy] for each cache entry.
  EvictionPolicy Function() policyFactory = () => EvictionPolicyImmediate();

  /// Acquires an image handle for the given source.
  ///
  /// Increments the reference count. If the image is not loaded, it starts
  /// loading. Call [onChanged] whenever the state of the image changes
  /// (loading, loaded, error).
  ui.Image? acquire(String source, VoidCallback onChanged) {
    final entry = _entries.putIfAbsent(
      source,
      () => _CachedImage(source, this),
    );
    entry.listeners.add(onChanged);
    entry.policy.acquire();

    if (entry.status == ImageStatus.idle) {
      entry.load();
    }

    return entry.image;
  }

  /// Releases an image handle for the given source.
  ///
  /// Decrements the reference count. If it reaches zero, the image is disposed.
  void release(String source, VoidCallback onChanged) {
    final entry = _entries[source];
    if (entry != null) {
      entry.listeners.remove(onChanged);
      entry.policy.release();
      if (entry.policy.shouldEvict) {
        entry.dispose();
        _entries.remove(source);
      }
    }
  }

  ui.Image? get(String source) => _entries[source]?.image;

  /// Gets the status of the cached image.
  ImageStatus getStatus(String source) =>
      _entries[source]?.status ?? ImageStatus.idle;

  /// Gets the error associated with the cached image, if any.
  Object? getError(String source) => _entries[source]?.error;

  /// Disposes of the cache and all its entries.
  void dispose() {
    for (final entry in _entries.values) {
      entry.dispose();
    }
    _entries.clear();
  }
}

enum ImageStatus { idle, loading, loaded, error }

class _CachedImage {
  final String source;
  final ImageCache cache;
  final Set<VoidCallback> listeners = {};

  ui.Image? image;
  ImageStatus status = ImageStatus.idle;
  late final EvictionPolicy policy;
  Object? error;

  _CachedImage(this.source, this.cache) {
    policy = cache.policyFactory();
  }

  void notify() {
    for (final listener in List.from(listeners)) {
      listener();
    }
  }

  Future<void> load() async {
    if (status == ImageStatus.loading) return;
    status = ImageStatus.loading;
    notify();

    try {
      final ui.Image loadedImage;
      final byteData = await cache.assetLoader.load(source);
      final bytes = Uint8List.sublistView(byteData);
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      loadedImage = frame.image;

      // If we were disposed while loading, throw away the result
      if (!policy.isReferenced) {
        loadedImage.dispose();
        return;
      }

      image = loadedImage;
      status = ImageStatus.loaded;
      notify();
    } catch (e) {
      error = e;
      status = ImageStatus.error;
      notify();
    }
  }

  void dispose() {
    image?.dispose();
    image = null;
    status = ImageStatus.idle;
    listeners.clear();
  }
}
