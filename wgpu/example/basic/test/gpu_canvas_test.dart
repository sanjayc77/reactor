import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'package:basic_example/gpu_canvas.dart';

class MockTextureSource implements TextureSource {
  @override
  final int textureId;
  @override
  final int frameIndex;
  const MockTextureSource(this.textureId, {this.frameIndex = 0});
}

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
      final portal = Portal('gpuTestPortal');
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
