import 'dart:ui' as ui;
import 'package:test/test.dart';
import 'package:reactor_ui/reactor_ui.dart';

/// A minimal [TextureSource] with a fixed id, for testing the View's GPU canvas
/// background composite without a real GPU backend.
class MockTextureSource implements TextureSource {
  @override
  final int textureId;
  const MockTextureSource(this.textureId);
}

/// A [View] that counts [renderScene] calls instead of submitting to an engine
/// surface, so tests can assert composite / bail behavior.
class _CountingView extends View {
  int renderCount = 0;
  _CountingView()
      : super(
          viewId: 0,
          physicalSize: const ui.Size(100, 100),
          devicePixelRatio: 2.0,
        );

  @override
  void renderScene(ui.Scene scene) {
    renderCount++;
  }
}

final _theme = ThemeData.dark();

void main() {
  group('View background texture registration', () {
    test('starts with a null background texture', () {
      final view = _CountingView();
      expect(view.backgroundTextureId, isNull);
    });

    test('can set and clear the background texture', () {
      final view = _CountingView();
      view.setBackgroundTexture(42);
      expect(view.backgroundTextureId, 42);
      view.setBackgroundTexture(null);
      expect(view.backgroundTextureId, isNull);
    });

    test('setting a new background texture invalidates the layout cache', () {
      final view = _CountingView();
      view.setBackgroundTexture(42);
      view.updateLayout(const Layout(size: ui.Size(100, 100)), _theme);
      expect(view.renderCount, 1);

      // Setting same textureId does not invalidate
      view.setBackgroundTexture(42);
      view.updateLayout(const Layout(size: ui.Size(100, 100)), _theme);
      expect(view.renderCount, 1);

      // Setting a new textureId invalidates the cache and forces re-composite
      view.setBackgroundTexture(99);
      view.updateLayout(const Layout(size: ui.Size(100, 100)), _theme);
      expect(view.renderCount, 2);
    });
  });

  group('View.updateLayout GPU canvas composite', () {
    test('composites (renders) when a background texture is present', () {
      final view = _CountingView();
      view.setBackgroundTexture(42);
      view.updateLayout(const Layout(size: ui.Size(100, 100)), _theme);
      expect(view.renderCount, 1);
      expect(view.backgroundTextureId, 42);
    });

    test('composites (renders) the fast path with no background texture', () {
      final view = _CountingView();
      view.updateLayout(const Layout(size: ui.Size(100, 100)), _theme);
      expect(view.renderCount, 1);
      expect(view.backgroundTextureId, isNull);
    });

    test('bails when layout is unchanged (quiescent)', () {
      final view = _CountingView();
      view.setBackgroundTexture(42);
      view.updateLayout(const Layout(size: ui.Size(100, 100)), _theme);
      expect(view.renderCount, 1);

      // Same layout, same texture => bail => no re-composite
      view.updateLayout(const Layout(size: ui.Size(100, 100)), _theme);
      expect(view.renderCount, 1);
    });

    test('re-composites when composite() is called directly', () {
      final view = _CountingView();
      view.setBackgroundTexture(42);
      view.updateLayout(const Layout(size: ui.Size(100, 100)), _theme);
      expect(view.renderCount, 1);

      // Same layout, same texture, but calling composite()
      // forces a re-composite.
      view.composite();
      view.updateLayout(const Layout(size: ui.Size(100, 100)), _theme);

      expect(view.renderCount, 2);
    });




    test('re-composites when size changes', () {
      final view = _CountingView();
      view.setBackgroundTexture(42);
      view.updateLayout(const Layout(size: ui.Size(100, 100)), _theme);
      expect(view.renderCount, 1);

      // Size changes => Layout inequality => re-composite
      view.updateLayout(const Layout(size: ui.Size(200, 200)), _theme);
      expect(view.renderCount, 2);
    });
  });
}
