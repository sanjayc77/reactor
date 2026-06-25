import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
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

class MockTextureSource implements TextureSource {
  @override
  final int textureId;
  @override
  final int frameIndex;
  const MockTextureSource(this.textureId, {this.frameIndex = 0});
}

/// A [View] that counts [renderScene] calls instead of submitting to an engine
/// surface, so tests can assert composite / bail behavior.
class CountingView extends View {
  int renderCount = 0;
  CountingView()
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

class LogChild extends Component {
  final String val;
  final List<String> logs;

  const LogChild(this.val, {required this.logs});

  @override
  get props => (val,);

  @override
  Iterable<Component>? render() {
    logs.add(val);
    return null;
  }
}

final theme = ThemeData.dark();

void main() {
  group('View.updateLayout GPU canvas composite', () {
    test('composites (renders) when a background texture is present', () {
      final view = CountingView();
      view.updateLayout(
        const Layout(size: ui.Size(100, 100), painter: _GpuTexturePainter(42)),
        theme,
      );
      expect(view.renderCount, 1);
    });

    test('composites (renders) the fast path with no background texture', () {
      final view = CountingView();
      view.updateLayout(const Layout(size: ui.Size(100, 100)), theme);
      expect(view.renderCount, 1);
    });

    test('bails when layout is unchanged (quiescent)', () {
      final view = CountingView();
      view.updateLayout(
        const Layout(size: ui.Size(100, 100), painter: _GpuTexturePainter(42)),
        theme,
      );
      expect(view.renderCount, 1);

      // Same layout, same texture => bail => no re-composite
      view.updateLayout(
        const Layout(size: ui.Size(100, 100), painter: _GpuTexturePainter(42)),
        theme,
      );
      expect(view.renderCount, 1);
    });

    test('setting a new background texture invalidates the layout cache', () {
      final view = CountingView();
      view.updateLayout(
        const Layout(size: ui.Size(100, 100), painter: _GpuTexturePainter(42)),
        theme,
      );
      expect(view.renderCount, 1);

      // Same layout, same texture => bail => no re-composite
      view.updateLayout(
        const Layout(size: ui.Size(100, 100), painter: _GpuTexturePainter(42)),
        theme,
      );
      expect(view.renderCount, 1);

      // New textureId in layout => painter inequality => re-composite
      view.updateLayout(
        const Layout(size: ui.Size(100, 100), painter: _GpuTexturePainter(99)),
        theme,
      );
      expect(view.renderCount, 2);
    });

    test('re-composites when size changes', () {
      final view = CountingView();
      view.updateLayout(
        const Layout(size: ui.Size(100, 100), painter: _GpuTexturePainter(42)),
        theme,
      );
      expect(view.renderCount, 1);

      // Size changes => Layout inequality => re-composite
      view.updateLayout(
        const Layout(size: ui.Size(200, 200), painter: _GpuTexturePainter(42)),
        theme,
      );
      expect(view.renderCount, 2);
    });
  });

  group('GpuCanvas Basic Tests', () {
    test('produces layout with GpuTexturePainter and correct size', () {
      final view = CountingView();
      final host = MockHost(view);

      final root = view.createRoot(
        const GpuCanvas(source: MockTextureSource(42)),
        host,
      );

      final reconciler = reconcile(root);
      reconciler.reconcile();

      final layout = view.layout;
      expect(layout, isNotNull);
      expect(layout!.children, isNotEmpty);
      final childLayout = layout.children!.first;
      expect(childLayout.painter, isA<GpuTexturePainter>());
      final painter = childLayout.painter as GpuTexturePainter;
      expect(painter.source.textureId, 42);
      expect(childLayout.size, const ui.Size(50, 50));
    });
  });

  group('GpuCanvas Portal Integration', () {
    test('renders quoted children through GpuCanvas portal exit', () {
      final view = CountingView();
      final portal = const Portal('gpuTestPortal');
      final logs = <String>[];
      final host = MockHost(view);

      final root = view.createRoot(
        GpuCanvas(
          source: const MockTextureSource(100),
          portal: portal,
          child: Quote(
            portal: portal,
            children: [LogChild('hello from quote', logs: logs)],
          ),
        ),
        host,
      );

      final reconciler = reconcile(root);
      reconciler.reconcile();

      // Verify that the child quoted in the tree is correctly rendered
      // inside GpuCanvas's portal.
      expect(logs, contains('hello from quote'));
    });
  });
}
