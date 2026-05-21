import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_ui/src/system/layout_system.dart';
import 'package:reactor_ui/src/services/asset_loader.dart';
import 'package:reactor_ui/src/services/view.dart';
import 'package:reactor_ui/src/services/host.dart';
import 'package:http/http.dart' as http;
import 'dart:typed_data';

class MockClient extends http.BaseClient {
  int getCount = 0;
  final Uint8List transparentImage = Uint8List.fromList([
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
    0x00,
    0x00,
    0x00,
    0x0D,
    0x49,
    0x48,
    0x44,
    0x52,
    0x00,
    0x00,
    0x00,
    0x01,
    0x00,
    0x00,
    0x00,
    0x01,
    0x08,
    0x06,
    0x00,
    0x00,
    0x00,
    0x1F,
    0x15,
    0xC4,
    0x89,
    0x00,
    0x00,
    0x00,
    0x0A,
    0x49,
    0x44,
    0x41,
    0x54,
    0x78,
    0x9C,
    0x63,
    0x00,
    0x01,
    0x00,
    0x00,
    0x05,
    0x00,
    0x01,
    0x0D,
    0x0A,
    0x2D,
    0xB4,
    0x00,
    0x00,
    0x00,
    0x00,
    0x49,
    0x45,
    0x4E,
    0x44,
    0xAE,
    0x42,
    0x60,
    0x82
  ]);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    getCount++;
    return http.StreamedResponse(
      Stream.value(transparentImage),
      200,
    );
  }
}

void main() {
  test('ImageCache manages reference counting', () async {
    final mockClient = MockClient();
    final loader = DefaultAssetLoader(httpClient: mockClient);
    final cache = ImageCache(loader);

    int loadedCount = 0;
    void onLoaded() => loadedCount++;

    const url = 'http://example.com/test.png';

    // 1. Acquire
    final img1 = cache.acquire(url, onLoaded);
    expect(img1, isNull);
    expect(mockClient.getCount, 1);

    // Wait for async load
    await Future.delayed(const Duration(milliseconds: 100));
    expect(loadedCount, 2);
    expect(cache.get(url), isNotNull);

    // 2. Acquire again (same URL)
    final img2 = cache.acquire(url, onLoaded);
    expect(img2, isNotNull);
    expect(mockClient.getCount, 1); // Should NOT fetch again

    // 3. Release one
    cache.release(url, onLoaded);
    expect(cache.get(url), isNotNull); // Still one ref

    // 4. Release last one
    cache.release(url, onLoaded);
    expect(cache.get(url), isNull); // Evicted
  });

  test('useImage hook integrates with ImageCache', () async {
    final mockClient = MockClient();
    Layout? result;
    const url = 'http://example.com/hook_test.png';

    final app = ContextProvider(
      context: constraintsContext,
      value: const BoxConstraints(maxWidth: 100, maxHeight: 100),
      child: Gather<Layout>(
        children: const [
          Image(source: url),
        ],
        then: (results) {
          if (results.isNotEmpty) {
            result = results.first;
          }
          // Forward the layout to the root Renderer's Gather
          return results.map((l) => Yeet(value: l)).toList();
        },
      ),
    );

    final loader = DefaultAssetLoader(httpClient: mockClient);
    final cache = ImageCache(loader);

    final view = View(
        viewId: 0,
        physicalSize: const ui.Size(800, 600),
        devicePixelRatio: 1.0);
    final renderer = Renderer(
      const SizedBox(),
      view: view,
      host: PlatformHost.instance,
    );
    final reconciler = renderer.reconciler;

    // Now update with the real app, providing our pre-configured cache
    reconciler.update(
      ContextProvider<ImageCache?>(
        context: imageCacheContext,
        value: cache,
        child: LayoutSystem(
          view: renderer.view,
          child: app,
        ),
      ),
    );
    reconciler.reconcile();

    // Initial state: loading (null image, size 0)
    expect(result?.size, ui.Size.zero);

    // Wait for load
    await Future.delayed(const Duration(milliseconds: 100));
    reconciler.reconcile();

    // Loaded state
    expect(result?.size, isNot(ui.Size.zero));
    expect(mockClient.getCount, 1);
  });
}
