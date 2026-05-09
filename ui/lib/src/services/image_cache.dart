import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:reactor_ui/reactor_ui.dart';
import 'eviction_policy.dart';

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
      final Uint8List bytes;
      if (source.startsWith('http')) {
        final response = await cache.httpClient.get(Uri.parse(source));
        if (response.statusCode != 200) {
          throw Exception('Failed to load image: ${response.statusCode}');
        }
        bytes = response.bodyBytes;
      } else {
        // Assume asset path (requires rootBundle usually, but for now we mock
        // or use basic io).
        // In a real Flutter app, we'd use rootBundle.load.
        throw UnimplementedError('Asset loading not implemented yet');
      }

      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();

      // If we were disposed while loading, throw away the result
      if (!policy.isReferenced) {
        frame.image.dispose();
        return;
      }

      image = frame.image;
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
