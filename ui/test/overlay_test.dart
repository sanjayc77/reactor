import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_ui/reactor_ui.dart';

class TestApp extends Component {
  final Component overlayChild;
  final void Function(void Function(bool)) onSetShowExposed;

  const TestApp({
    super.key,
    required this.overlayChild,
    required this.onSetShowExposed,
  });

  @override
  get props => (overlayChild,);

  @override
  Iterable<Component>? render() {
    final (show, setShow) = useState(false);
    onSetShowExposed(setShow);

    if (show) {
      useOverlay(overlayChild);
    }

    return const SizedBox(width: 100, height: 100);
  }
}

void main() {
  testWidgets('Overlay System - Capture, Stack, and Teardown', (tester) async {
    final view = TestView(
      viewId: 0,
      physicalSize: const ui.Size(200, 200),
      devicePixelRatio: 1.0,
    );
    final host = MockHost(view);

    void Function(bool)? setShow;

    final app = TestApp(
      overlayChild: const SizedBox(key: 'overlay', width: 50, height: 50),
      onSetShowExposed: (setter) => setShow = setter,
    );

    // 1. Mount the app (overlay is hidden initially)
    view.mount(app, host: host);
    view.renderer.reconcile();

    // Under createRoot, the hierarchy is:
    // HostSystem -> EventSystem -> LayoutSystem -> OverlaySystem ->
    // _OverlayCoordinator -> app
    // The coordinator's layout children contain the app layout at index 0.
    expect(view.layout, isNotNull);
    expect(view.layout!.children, isNotNull);
    expect(view.layout!.children!.length, 1);

    // 2. Trigger show overlay (renders overlay subtree)
    setShow!(true);
    view.renderer.reconcile();

    // Coordinator layout children now contain the app layout (index 0)
    // and the overlay layout (index 1).
    expect(view.layout!.children!.length, 2);
    final overlayLayout = view.layout!.children![1];
    expect(overlayLayout.size, const ui.Size(50, 50));
    // Stacks at (0, 0) fullscreen in Phase 1
    expect(overlayLayout.offset, ui.Offset.zero);

    // 3. Trigger hide overlay (cleans up/disposes overlay subtree)
    setShow!(false);
    view.renderer.reconcile();

    expect(view.layout!.children!.length, 1);
  });
}
