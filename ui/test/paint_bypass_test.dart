import 'dart:ui' as ui;
import 'package:test/test.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_ui/src/services/view.dart';
import 'package:reactor_ui/src/system/layout_system.dart';

class MockView extends View {
  int renderCount = 0;

  MockView()
      : super(
          viewId: 0,
          physicalSize: const ui.Size(100, 100),
          devicePixelRatio: 1.0,
        );

  @override
  void render(ui.Picture picture, Layout layout) {
    renderCount++;
    super.render(picture, layout);
  }
}

class TestBypassApp extends Component {
  final int value;
  const TestBypassApp(this.value);

  @override
  get props => (value,);

  @override
  Iterable<Component>? render() {
    return [
      const Padding(
        padding: EdgeInsets.all(10),
        child: SizedBox(width: 50, height: 50),
      )
    ];
  }
}

void main() {
  test('LayoutSystem bypasses painting when layout tree is value-equal', () {
    final view = MockView();

    final app = LayoutSystem(
      view: view,
      child: const TestBypassApp(1),
    );

    final reconciler = reconcile(app);

    // 1. Initial build & paint
    reconciler.reconcile();
    expect(view.renderCount, equals(1));

    // 2. Re-trigger reconciliation via reassemble.
    // This forces the entire layout pass to run again, but since the layout
    // tree is identical, painting must be bypassed.
    reconciler.reassemble();
    reconciler.reconcile();

    // Render count should still be 1!
    expect(view.renderCount, equals(1));
  });
}
