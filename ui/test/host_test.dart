import 'dart:typed_data';
import 'package:test/test.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_ui/src/services/host.dart';
import 'package:reactor_ui/src/system/host_system.dart';

void main() {
  group('Host tests', () {
    late Host originalHost;

    setUp(() {
      originalHost = PlatformHost.instance;
    });

    tearDown(() {
      PlatformHost.instance = originalHost;
    });

    test('can swap PlatformHost.instance with MockHost', () {
      final mock = MockHost();
      PlatformHost.instance = mock;
      expect(PlatformHost.instance, same(mock));
    });

    test('MockHost defaults', () {
      final mock = MockHost();
      expect(mock.implicitView, isNotNull);
      expect(mock.implicitView!.viewId, equals(0));
      expect(mock.implicitView!.physicalSize.width, equals(800));
      expect(mock.implicitView!.physicalSize.height, equals(600));
      expect(mock.implicitView!.devicePixelRatio, equals(1.0));
    });

    test(
      'MockHost loadStaticAsset returns bytes from registerAssetBytes',
      () async {
        final mock = MockHost();
        final expectedData = ByteData(4)..setInt32(0, 42);
        mock.registerAssetBytes('my_asset', expectedData);

        final data = await mock.loadStaticAsset('my_asset');
        expect(data.getInt32(0), equals(42));
      },
    );

    test('MockHost loadStaticAsset throws on unknown asset', () async {
      final mock = MockHost();
      expect(
        () => mock.loadStaticAsset('nonexistent'),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('MockHost scheduleFrame increments scheduleFrameCount', () {
      final mock = MockHost();
      expect(mock.scheduleFrameCount, equals(0));
      mock.scheduleFrame();
      expect(mock.scheduleFrameCount, equals(1));
    });

    test(
      'HostSystem provides Host via context and renderComponent sets it up',
      () {
        final mockHost = MockHost();
        Host? resolvedHost;
        final app = MockComponent((host) {
          resolvedHost = host;
        });

        final view = mockHost.implicitView!;
        view.mount(app, host: mockHost);
        final renderer = view.renderer;
        renderer.reconcile();

        expect(resolvedHost, same(mockHost));
      },
    );
  });
}

class MockComponent extends Component {
  final void Function(Host) callback;
  const MockComponent(this.callback);

  @override
  Iterable<Component>? render() {
    final host = useContext(hostContext);
    callback(host);
    return const [SizedBox()];
  }
}
