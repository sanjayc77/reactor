import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:http/http.dart' as http;
import 'package:reactor_ui/reactor_ui.dart';
import 'host.dart';

/// Context for accessing the [AssetLoader].
final assetLoaderContext = createContext<AssetLoader>(
  DefaultAssetLoader(),
  'AssetLoader',
);

/// A service to load assets from various sources, including local packages and
/// remote networks.
abstract class AssetLoader {
  /// Loads raw bytes for the resource at [uri].
  Future<ByteData> load(String uri);

  /// Lists all static assets available (if supported).
  Future<List<String>> list();
}

/// The default implementation of [AssetLoader] which uses [Host] for local
/// assets and an HTTP client for network URIs.
class DefaultAssetLoader implements AssetLoader {
  final Host host;
  final http.Client httpClient;

  DefaultAssetLoader({Host? host, http.Client? httpClient})
    : host = host ?? PlatformHost.instance,
      httpClient = httpClient ?? http.Client();

  @override
  Future<ByteData> load(String uri) async {
    if (uri.startsWith('http://') || uri.startsWith('https://')) {
      final response = await httpClient.get(Uri.parse(uri));
      if (response.statusCode != 200) {
        throw Exception(
          'Failed to load asset from network ($uri): ${response.statusCode}',
        );
      }
      return response.bodyBytes.buffer.asByteData();
    } else {
      return host.loadStaticAsset(uri);
    }
  }

  @override
  Future<List<String>> list() async {
    try {
      final manifestData = await load('AssetManifest.json');
      final String manifestJsonString = utf8.decode(
        manifestData.buffer.asUint8List(),
      );
      final Map<String, dynamic> manifestMap =
          json.decode(manifestJsonString) as Map<String, dynamic>;
      return manifestMap.keys.toList();
    } catch (e) {
      return [];
    }
  }
}

/// A hook that loads and decodes assets of type [T].
///
/// Under the hood, it utilizes [useAsync] to load raw data from the
/// configured [AssetLoader]. If [T] is [ui.Image], it delegates to
/// [ImageCache] to leverage framework caching and eviction policies.
///
/// Supported types:
/// - [ui.ByteData]: Returns raw bytes.
/// - [String]: Returns UTF-8 decoded string.
/// - [ui.Image]: Returns cached decoded image.
AsyncValue<T> useAsset<T>(String source, [String? debugLabel]) {
  final loader = useContext(assetLoaderContext);

  if (T == ui.Image) {
    final cache = useContext(imageCacheContext);
    if (cache == null) {
      throw StateError(
        'An ImageCache is required to load ui.Image assets. '
        'Ensure a HostSystem is placed in the ancestor tree.',
      );
    }
    final (tick, setTick) = useState(
      0,
      debugLabel != null ? '$debugLabel:tick' : 'useAsset:tick',
    );
    void rebuild() => setTick(tick + 1);

    final rebuildRef = useRef<void Function()>(rebuild);
    rebuildRef.value = rebuild;

    useEffect(
      () {
        void stableRebuild() => rebuildRef.value();
        cache.acquire(source, stableRebuild);
        return () => cache.release(source, stableRebuild);
      },
      [source, cache],
      debugLabel != null ? '$debugLabel:effect' : 'useAsset:effect',
    );

    final image = cache.get(source);
    final error = cache.getError(source);

    if (error != null) {
      return AsyncError<T>(error);
    }
    if (image != null) {
      return AsyncData<T>(image as T);
    }
    return AsyncLoading<T>();
  }

  final bytesVal = useAsync(
    () => loader.load(source),
    [loader, source],
    debugLabel != null ? '$debugLabel:async' : 'useAsset:async',
  );

  switch (bytesVal) {
    case AsyncLoading():
      return AsyncLoading<T>();
    case AsyncError(:final error):
      return AsyncError<T>(error);
    case AsyncData(:final data):
      if (T == ByteData || T == dynamic) {
        return AsyncData<T>(data as T);
      }
      if (T == String) {
        try {
          final decoded = utf8.decode(data.buffer.asUint8List());
          return AsyncData<T>(decoded as T);
        } catch (e) {
          return AsyncError<T>(e);
        }
      }
      throw UnsupportedError(
        'useAsset does not support type $T. '
        'Supported types: ui.Image, ByteData, String.',
      );
  }
}
