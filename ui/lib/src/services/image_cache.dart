import 'dart:async';
import 'dart:ui' as ui;
import 'package:http/http.dart' as http;
import 'package:meta/meta.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'eviction_policy.dart';

typedef VoidCallback = void Function();
typedef ImageLoader = Future<ui.Image> Function(String source);

/// Context for accessing the [ImageCache].
final imageCacheContext = createContext<ImageCache>(null, 'ImageCache');

/// A central manager for image handles and their lifecycles.
class ImageCache {
  @internal
  ImageCache();

  http.Client httpClient = http.Client();
  final Map<String, _CachedImage> _entries = {};

  /// A factory that creates a new [EvictionPolicy] for each cache entry.
  EvictionPolicy Function() policyFactory = () => EvictionPolicyImmediate();

  /// A loader callback to load and decode local images. Must be configured by
  /// the host application or test harness to support local image loading.
  ImageLoader? imageLoader;

  /// Acquires an image handle for the given source.
  ///
  /// Increments the reference count. If the image is not loaded, it starts
  /// loading. Call [onChanged] whenever the state of the image changes
  /// (loading, loaded, error).
  ui.Image? acquire(String source, VoidCallback onChanged) {
    final entry =
        _entries.putIfAbsent(source, () => _CachedImage(source, this));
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

  /// Disposes of the cache and all its entries.
  void dispose() {
    for (final entry in _entries.values) {
      entry.dispose();
    }
    _entries.clear();
    httpClient.close();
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
      if (source.startsWith('http')) {
        final response = await cache.httpClient.get(Uri.parse(source));
        if (response.statusCode != 200) {
          throw Exception('Failed to load image: ${response.statusCode}');
        }
        final bytes = response.bodyBytes;
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        loadedImage = frame.image;
      } else {
        if (cache.imageLoader == null) {
          throw Exception(
              'No ImageLoader configured on ImageCache to load: $source');
        }
        loadedImage = await cache.imageLoader!(source);
      }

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
