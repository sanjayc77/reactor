import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'package:basic_example/gpu_canvas.dart';

class MockTextureSource implements TextureSource {
  @override
  final int textureId;
  const MockTextureSource(this.textureId);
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
    test('sets background texture on View during build', () {
      final view = CountingView();
      
      final reconciler = reconcile(
        ContextProvider<View?>(
          context: viewContext,
          value: view,
          child: const GpuCanvas(
            source: MockTextureSource(42),
          ),
        ),
      );

      expect(view.backgroundTextureId, 42);

      // Verify clean up on unmount
      reconciler.update(
        ContextProvider<View?>(
          context: viewContext,
          value: view,
          child: const SizedBox(),
        ),
      );
      reconciler.reconcile();
      
      expect(view.backgroundTextureId, isNull);
    });
  });

  group('GpuCanvas Portal Integration', () {
    test('renders quoted children through GpuCanvas portal exit', () {
      final view = CountingView();
      final portal = Portal('gpuTestPortal');
      final logs = <String>[];

      reconcile(
        ContextProvider<View?>(
          context: viewContext,
          value: view,
          child: GpuCanvas(
            source: const MockTextureSource(100),
            portal: portal,
            child: Quote(
              portal: portal,
              children: [LogChild('hello from quote', logs: logs)],
            ),
          ),
        ),
      );

      // Verify that the child quoted in the tree is correctly rendered
      // inside GpuCanvas's portal.
      expect(logs, contains('hello from quote'));
    });
  });
}
