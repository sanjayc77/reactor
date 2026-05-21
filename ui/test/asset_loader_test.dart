import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_testing;
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_ui/src/services/host.dart';
import 'package:reactor_ui/src/system/host_system.dart';
import 'package:reactor_ui/src/services/asset_loader.dart';
import 'package:test/test.dart';
import 'utils/mock_host.dart';

class AssetTestComponent extends Component {
  final (dynamic, Object?, bool) Function() hookCall;

  const AssetTestComponent(this.hookCall);

  @override
  Iterable<Component>? render() {
    hookCall();
    return null;
  }
}

void main() {
  group('AssetLoader & DefaultAssetLoader', () {
    test('DefaultAssetLoader loads local asset from Host', () async {
      final mockHost = MockHost();
      final expectedData = ByteData(4)..setInt32(0, 100);
      mockHost.registerAssetBytes('test.bin', expectedData);

      final loader = DefaultAssetLoader(host: mockHost);
      final data = await loader.load('test.bin');
      expect(data.getInt32(0), equals(100));
    });

    test('DefaultAssetLoader loads network asset from http.Client', () async {
      final mockClient = http_testing.MockClient((request) async {
        if (request.url.toString() == 'https://example.com/asset.txt') {
          return http.Response('hello network', 200);
        }
        return http.Response('not found', 404);
      });

      final loader = DefaultAssetLoader(httpClient: mockClient);
      final data = await loader.load('https://example.com/asset.txt');
      final str = utf8.decode(data.buffer.asUint8List());
      expect(str, equals('hello network'));
    });

    test('DefaultAssetLoader load throws on HTTP error', () async {
      final mockClient = http_testing.MockClient((request) async {
        return http.Response('not found', 404);
      });

      final loader = DefaultAssetLoader(httpClient: mockClient);
      expect(
        () => loader.load('https://example.com/asset.txt'),
        throwsException,
      );
    });

    test('DefaultAssetLoader list parses AssetManifest.json', () async {
      final mockHost = MockHost();
      final manifestJson = json.encode({
        'assets/image1.png': ['assets/image1.png'],
        'assets/image2.png': ['assets/image2.png'],
      });
      mockHost.registerAssetBytes(
        'AssetManifest.json',
        ByteData.sublistView(utf8.encode(manifestJson)),
      );

      final loader = DefaultAssetLoader(host: mockHost);
      final assets = await loader.list();
      expect(assets, containsAll(['assets/image1.png', 'assets/image2.png']));
    });
  });

  group('useAsset hook', () {
    late Host originalHost;

    setUp(() {
      originalHost = PlatformHost.instance;
    });

    tearDown(() {
      PlatformHost.instance = originalHost;
    });

    test('loads String asset via useAsset<String>', () async {
      final mockHost = MockHost();
      mockHost.registerAssetBytes(
        'greeting.txt',
        ByteData.sublistView(utf8.encode('Hello World!')),
      );
      PlatformHost.instance = mockHost;

      dynamic lastData;
      Object? lastError;
      bool? lastIsLoading;

      final component = AssetTestComponent(() {
        final (data, error, isLoading) = useAsset<String>('greeting.txt');
        lastData = data;
        lastError = error;
        lastIsLoading = isLoading;
        return (data, error, isLoading);
      });

      int updateCount = 0;
      final reconciler = Reconciler(
        HostSystem(
          host: mockHost,
          child: component,
        ),
        (_) => updateCount++,
      );

      reconciler.reconcile();

      // First render: loading
      expect(lastIsLoading, isTrue);
      expect(lastData, isNull);

      // Reset count to verify future completion triggers update
      updateCount = 0;

      // Wait for async load to finish
      await Future.delayed(Duration.zero);

      expect(updateCount, equals(1));
      reconciler.reconcile();

      // Second render: loaded
      expect(lastIsLoading, isFalse);
      expect(lastData, equals('Hello World!'));
      expect(lastError, isNull);
    });
  });
}
