import 'dart:ui' as ui;
import 'package:test/test.dart';
import 'package:reactor_ui/reactor_ui.dart';

class _GpuTexturePainter extends Painter {
  final int textureId;
  const _GpuTexturePainter(this.textureId);

  @override
  void draw(PaintContext ctx, ui.Offset offset, Layout layout) {
    ctx.addTexture(textureId, offset, layout.size);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is _GpuTexturePainter && textureId == other.textureId);

  @override
  int get hashCode => textureId.hashCode;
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
  group('View.updateLayout GPU canvas composite', () {
    test('composites (renders) when a background texture is present', () {
      final view = _CountingView();
      view.updateLayout(
        const Layout(size: ui.Size(100, 100), painter: _GpuTexturePainter(42)),
        _theme,
      );
      expect(view.renderCount, 1);
    });

    test('composites (renders) the fast path with no background texture', () {
      final view = _CountingView();
      view.updateLayout(const Layout(size: ui.Size(100, 100)), _theme);
      expect(view.renderCount, 1);
    });

    test('bails when layout is unchanged (quiescent)', () {
      final view = _CountingView();
      view.updateLayout(
        const Layout(size: ui.Size(100, 100), painter: _GpuTexturePainter(42)),
        _theme,
      );
      expect(view.renderCount, 1);

      // Same layout, same texture => bail => no re-composite
      view.updateLayout(
        const Layout(size: ui.Size(100, 100), painter: _GpuTexturePainter(42)),
        _theme,
      );
      expect(view.renderCount, 1);
    });

    test('setting a new background texture invalidates the layout cache', () {
      final view = _CountingView();
      view.updateLayout(
        const Layout(size: ui.Size(100, 100), painter: _GpuTexturePainter(42)),
        _theme,
      );
      expect(view.renderCount, 1);

      // Same layout, same texture => bail => no re-composite
      view.updateLayout(
        const Layout(size: ui.Size(100, 100), painter: _GpuTexturePainter(42)),
        _theme,
      );
      expect(view.renderCount, 1);

      // New textureId in layout => painter inequality => re-composite
      view.updateLayout(
        const Layout(size: ui.Size(100, 100), painter: _GpuTexturePainter(99)),
        _theme,
      );
      expect(view.renderCount, 2);
    });

    test('re-composites when size changes', () {
      final view = _CountingView();
      view.updateLayout(
        const Layout(size: ui.Size(100, 100), painter: _GpuTexturePainter(42)),
        _theme,
      );
      expect(view.renderCount, 1);

      // Size changes => Layout inequality => re-composite
      view.updateLayout(
        const Layout(size: ui.Size(200, 200), painter: _GpuTexturePainter(42)),
        _theme,
      );
      expect(view.renderCount, 2);
    });
  });
}
