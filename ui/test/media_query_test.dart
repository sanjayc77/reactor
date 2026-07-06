import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_ui/reactor_ui.dart';

class ResponsiveObserver extends Component {
  final void Function(MediaQueryData data, Breakpoint breakpoint) onRender;

  const ResponsiveObserver({super.key, required this.onRender});

  @override
  get props => (onRender,);

  @override
  Iterable<Component>? render() {
    final mediaQuery = useMediaQuery();
    final breakpoint = useBreakpoint();
    onRender(mediaQuery, breakpoint);
    return null;
  }
}

void main() {
  group('reactor_ui MediaQuery & Responsive Breakpoints', () {
    testWidgets('MediaQuery propagates screen size and responds to updates', (
      tester,
    ) async {
      final view = TestView(
        viewId: 0,
        physicalSize: const ui.Size(400, 800), // Portrait (XS)
        devicePixelRatio: 2.0,
      );
      final host = MockHost(view);

      MediaQueryData? observedData;
      Breakpoint? observedBreakpoint;

      final app = ResponsiveObserver(
        onRender: (data, bp) {
          observedData = data;
          observedBreakpoint = bp;
        },
      );

      // Mount and render initially
      view.mount(app, host: host);
      view.renderer.reconcile();

      expect(observedData, isNotNull);
      // logical width = 400 / 2 = 200, logical height = 800 / 2 = 400
      expect(observedData!.width, 200.0);
      expect(observedData!.height, 400.0);
      expect(observedData!.orientation, Orientation.portrait);
      expect(observedBreakpoint, Breakpoint.xs);

      // Trigger a resize (Landscape, Small breakpoint: logical width = 1400 / 2 = 700)
      view.physicalSize = const ui.Size(1400, 800);
      view.notifyListeners();
      view.renderer.reconcile();

      expect(observedData!.width, 700.0);
      expect(observedData!.height, 400.0);
      expect(observedData!.orientation, Orientation.landscape);
      expect(observedBreakpoint, Breakpoint.sm);
    });

    testWidgets('useBreakpointValue resolution inside render', (tester) async {
      final view = TestView(
        viewId: 0,
        physicalSize: const ui.Size(1000, 1000), // MD breakpoint (>=960)
        devicePixelRatio: 1.0,
      );
      final host = MockHost(view);

      String? resolvedValue;

      final app = Builder(
        builder: () {
          resolvedValue = useBreakpointValue<String>(
            xs: 'extra-small',
            sm: 'small',
            md: 'medium',
            lg: 'large',
          );
          return null;
        },
      );

      view.mount(app, host: host);
      view.renderer.reconcile();

      expect(resolvedValue, 'medium');

      // Resize to XS (logical width 500)
      view.physicalSize = const ui.Size(500, 1000);
      view.notifyListeners();
      view.renderer.reconcile();

      expect(resolvedValue, 'extra-small');
    });
  });
}
