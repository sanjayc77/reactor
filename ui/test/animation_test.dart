import 'dart:ui' as ui;
import 'package:test/test.dart';
import 'package:reactor_ui/reactor_ui.dart';

void main() {
  group('Easing tests', () {
    test('Linear solving is identity', () {
      expect(Easing.linear.solve(0.0), 0.0);
      expect(Easing.linear.solve(0.5), 0.5);
      expect(Easing.linear.solve(1.0), 1.0);
    });

    test('Cubic curves solve correctly', () {
      expect(Easing.cubicIn.solve(0.0), 0.0);
      expect(Easing.cubicIn.solve(1.0), 1.0);
      // CubicIn curve: t^3. At 0.5, 0.5^3 = 0.125
      expect(Easing.cubicIn.solve(0.5), closeTo(0.125, 1e-5));

      expect(Easing.cubicOut.solve(0.0), 0.0);
      expect(Easing.cubicOut.solve(1.0), 1.0);
      // CubicOut curve: --t * t * t + 1. At 0.5, -0.5 * 0.5 * 0.5 + 1 = 0.875
      expect(Easing.cubicOut.solve(0.5), closeTo(0.875, 1e-5));
    });

    test('Custom CubicBezierEasing bisection solving', () {
      const cubic = Easing.cubic(0.25, 0.1, 0.25, 1.0);
      expect(cubic.solve(0.0), 0.0);
      expect(cubic.solve(1.0), 1.0);
      // Verify solving at midpoint is between 0 and 1
      final solvedMid = cubic.solve(0.5);
      expect(solvedMid, greaterThan(0.0));
      expect(solvedMid, lessThan(1.0));
      expect(cubic, equals(const Easing.cubic(0.25, 0.1, 0.25, 1.0)));
      expect(cubic, isNot(equals(const Easing.cubic(0.25, 0.2, 0.25, 1.0))));
    });

    test('Custom BackOut and ElasticOut parameterizations', () {
      const defaultBack = Easing.back();
      const customBack = Easing.back(3.0);
      expect(defaultBack.solve(0.5), isNot(equals(customBack.solve(0.5))));

      const defaultElastic = Easing.elastic();
      const customElastic = Easing.elastic(0.5);
      expect(
        defaultElastic.solve(0.5),
        isNot(equals(customElastic.solve(0.5))),
      );
    });

    test('DurationNumExtension conversions', () {
      expect(2.seconds, equals(const Duration(seconds: 2)));
      expect(1.5.seconds, equals(const Duration(milliseconds: 1500)));
      expect(500.milliseconds, equals(const Duration(milliseconds: 500)));
      expect(250.ms, equals(const Duration(milliseconds: 250)));
    });
  });

  group('Spring physics tests', () {
    test('Spring solver converges toward target', () {
      const spring = Spring(stiffness: 100.0, damping: 10.0, mass: 1.0);

      // Solve starting at 0.0, target 100.0
      var pos = 0.0;
      var vel = 0.0;

      // Solve over a few steps of 100ms
      for (int i = 0; i < 5; i++) {
        final (nextPos, nextVel) = spring.solve(
          dt: 0.1,
          current: pos,
          velocity: vel,
          target: 100.0,
        );
        pos = nextPos;
        vel = nextVel;
      }

      // Check it moves towards 100
      expect(pos, greaterThan(20.0));
      expect(pos, lessThan(150.0)); // damping prevents excessive overshoot
    });
  });

  group('Implicit local motion tests', () {
    test('Standalone Motion animates values on target change', () {
      final mockHost = MockHost();
      final view = mockHost.implicitView!;

      late void Function(MotionProps) updateTarget;
      Layout? renderedLayout;

      final app = _StatefulMotionWrapper((updateFn, currentLayout) {
        updateTarget = updateFn;
        renderedLayout = currentLayout;
      });

      view.mount(app, host: mockHost);
      view.renderer.reconcile();

      // Initial layout check (should be at 0.0)
      expect(renderedLayout, isNotNull);
      expect(renderedLayout!.transform, isNull);

      // Start transition to x: 100.0
      updateTarget(const MotionProps(x: 100.0));
      view.renderer.reconcile();

      // Tick 0ms (first frame initializes start props)
      mockHost.pumpFrame(Duration.zero);
      view.renderer.reconcile();

      // Tick 50ms (linear progress 0.5 should make x: 50.0)
      mockHost.pumpFrame(const Duration(milliseconds: 50));
      view.renderer.reconcile();

      expect(renderedLayout, isNotNull);
      expect(renderedLayout!.transform, isNotNull);

      // Transform matrix has translation in storage [12, 13, 14] for (x, y, z)
      // Since it is 2D translation, x translation is in storage[12]
      expect(renderedLayout!.transform!.storage[12], closeTo(50.0, 1e-2));

      // Tick 100ms (complete)
      mockHost.pumpFrame(const Duration(milliseconds: 100));
      view.renderer.reconcile();

      expect(renderedLayout!.transform!.storage[12], closeTo(100.0, 1e-2));
    });
  });

  group('Timeline sequencing tests', () {
    test('Timeline coordinates sequences and staggers', () {
      final mockHost = MockHost();
      final view = mockHost.implicitView!;

      Layout? renderedLayout;

      final app = Render(
        child: Timeline(
          sequence: (tl) => tl
              .add(
                const .local('box1'),
                x: 100.0,
                duration: const Duration(milliseconds: 100),
                easing: .linear,
              )
              .add(
                const .local('box2'),
                y: 200.0,
                duration: const Duration(milliseconds: 100),
                easing: .linear,
                offset: const .relative(-50),
              ),
          child: const Stack(
            children: [
              Motion(
                key: .local('box1'),
                child: SizedBox(width: 10, height: 10),
              ),
              Motion(
                key: .local('box2'),
                child: SizedBox(width: 10, height: 10),
              ),
            ],
          ),
        ),
        delegate: CallbackLayoutDelegate((l) => renderedLayout = l),
      );

      view.mount(app, host: mockHost);
      view.renderer.reconcile();

      // Frame at 0ms (timeline starts)
      mockHost.pumpFrame(Duration.zero);
      view.renderer.reconcile();

      var box1 = renderedLayout!.children![0];
      var box2 = renderedLayout!.children![1];
      expect(box1.transform, isNull);
      expect(box2.transform, isNull);

      // Frame at 50ms (box1 at 50%, box2 not started)
      mockHost.pumpFrame(const Duration(milliseconds: 50));
      view.renderer.reconcile();
      box1 = renderedLayout!.children![0];
      box2 = renderedLayout!.children![1];
      expect(box1.transform!.storage[12], closeTo(50.0, 1e-2));
      expect(box2.transform, isNull);

      // Frame at 100ms (box1 completed at 100.0, box2 at 50% => y: 100.0)
      mockHost.pumpFrame(const Duration(milliseconds: 100));
      view.renderer.reconcile();
      box1 = renderedLayout!.children![0];
      box2 = renderedLayout!.children![1];
      expect(box1.transform!.storage[12], closeTo(100.0, 1e-2));
      expect(box2.transform!.storage[13], closeTo(100.0, 1e-2));

      // Frame at 150ms (box2 completed at 200.0)
      mockHost.pumpFrame(const Duration(milliseconds: 150));
      view.renderer.reconcile();
      box1 = renderedLayout!.children![0];
      box2 = renderedLayout!.children![1];
      expect(box1.transform!.storage[12], closeTo(100.0, 1e-2));
      expect(box2.transform!.storage[13], closeTo(200.0, 1e-2));
    });
  });

  group('Shared Element Transition (SET) tests', () {
    test('MotionRegistry saves snapshot and calculates inverse transform on '
        'transition', () {
      final mockHost = MockHost();
      final view = mockHost.implicitView!;

      late void Function() triggerSwap;
      Layout? renderedLayout;

      final app = Render(
        child: _PageSwapWrapper((swapFn) {
          triggerSwap = swapFn;
        }),
        delegate: _PageSwapLayoutDelegate((l) => renderedLayout = l),
      );

      view.mount(app, host: mockHost);
      view.renderer.reconcile();

      // Frame at 0ms (Page A is mounted and layout offset is established)
      mockHost.pumpFrame(Duration.zero);
      view.renderer.reconcile();

      expect(renderedLayout, isNotNull);
      expect(renderedLayout!.size.width, equals(50.0));
      expect(renderedLayout!.offset, equals(const ui.Offset(20.0, 30.0)));

      // Trigger swap to Page B
      triggerSwap();
      view.renderer.reconcile();

      // Page B is now mounted.
      // Pump frame at 10ms. Post-frame callback will resolve coordinates.
      mockHost.pumpFrame(const Duration(milliseconds: 10));
      view.renderer.reconcile();

      // Target position is global (200, 300). Ghost was at (20, 30).
      // Initial offset should be ghost - target:
      // (20-200, 30-300) = (-180, -270)
      expect(renderedLayout!.size.width, equals(100.0));
      expect(renderedLayout!.children!.first.transform, isNotNull);
      expect(
        renderedLayout!.children!.first.transform!.storage[12],
        closeTo(-180.0, 1e-2),
      );
      expect(
        renderedLayout!.children!.first.transform!.storage[13],
        closeTo(-270.0, 1e-2),
      );

      // Tick 60ms (linear progress 0.5 => translation should be half)
      mockHost.pumpFrame(const Duration(milliseconds: 60));
      view.renderer.reconcile();
      expect(
        renderedLayout!.children!.first.transform!.storage[12],
        closeTo(-90.0, 1e-2),
      );
      expect(
        renderedLayout!.children!.first.transform!.storage[13],
        closeTo(-135.0, 1e-2),
      );

      // Tick 110ms (complete => transform should be identity/null)
      mockHost.pumpFrame(const Duration(milliseconds: 110));
      view.renderer.reconcile();
      expect(renderedLayout!.children!.first.transform, isNull);
    });
  });

  group('Loop and repeat tests', () {
    test('Motion easing loop restarts on completion', () {
      final mockHost = MockHost();
      final view = mockHost.implicitView!;

      late void Function(MotionProps, bool, bool) updateTarget;
      Layout? renderedLayout;

      final app = _StatefulLoopingMotionWrapper((updateFn, currentLayout) {
        updateTarget = updateFn;
        renderedLayout = currentLayout;
      });

      view.mount(app, host: mockHost);
      view.renderer.reconcile();

      // Helper to extract translation value
      double getTranslation(Layout? l) => l?.transform?.storage[12] ?? 0.0;

      // Start looping transition to x: 100.0
      updateTarget(const MotionProps(x: 100.0), true, false);
      view.renderer.reconcile();

      mockHost.pumpFrame(Duration.zero);
      view.renderer.reconcile();

      // At 50ms, x should be 50.0
      mockHost.pumpFrame(const Duration(milliseconds: 50));
      view.renderer.reconcile();
      expect(getTranslation(renderedLayout), closeTo(50.0, 1e-2));

      // At 100ms, it completes one pass and immediately restarts from 0.0
      mockHost.pumpFrame(const Duration(milliseconds: 100));
      view.renderer.reconcile();
      expect(getTranslation(renderedLayout), closeTo(0.0, 1e-2));

      // At 150ms, x should be 50.0 again (second pass)
      mockHost.pumpFrame(const Duration(milliseconds: 150));
      view.renderer.reconcile();
      expect(getTranslation(renderedLayout), closeTo(50.0, 1e-2));
    });

    test('Motion alternating loop oscillates on completion', () {
      final mockHost = MockHost();
      final view = mockHost.implicitView!;

      late void Function(MotionProps, bool, bool) updateTarget;
      Layout? renderedLayout;

      final app = _StatefulLoopingMotionWrapper((updateFn, currentLayout) {
        updateTarget = updateFn;
        renderedLayout = currentLayout;
      });

      view.mount(app, host: mockHost);
      view.renderer.reconcile();

      // Helper to extract translation value
      double getTranslation(Layout? l) => l?.transform?.storage[12] ?? 0.0;

      // Start alternating looping transition to x: 100.0
      updateTarget(const MotionProps(x: 100.0), true, true);
      view.renderer.reconcile();

      mockHost.pumpFrame(Duration.zero);
      view.renderer.reconcile();

      // At 50ms, x should be 50.0
      mockHost.pumpFrame(const Duration(milliseconds: 50));
      view.renderer.reconcile();
      expect(getTranslation(renderedLayout), closeTo(50.0, 1e-2));

      // At 100ms, it reaches 100.0 and swaps directions
      mockHost.pumpFrame(const Duration(milliseconds: 100));
      view.renderer.reconcile();
      expect(getTranslation(renderedLayout), closeTo(100.0, 1e-2));

      // At 150ms, it animates back and should be 50.0 (lerping from 100 to 0)
      mockHost.pumpFrame(const Duration(milliseconds: 150));
      view.renderer.reconcile();
      expect(getTranslation(renderedLayout), closeTo(50.0, 1e-2));

      // At 200ms, it reaches 0.0 and swaps again
      mockHost.pumpFrame(const Duration(milliseconds: 200));
      view.renderer.reconcile();
      expect(getTranslation(renderedLayout), closeTo(0.0, 1e-2));
    });

    test('Motion loop with initial value resets cleanly on interruption', () {
      final mockHost = MockHost();
      final view = mockHost.implicitView!;

      Layout? renderedLayout;
      final app = Render(
        child: const Motion(
          initial: MotionProps(x: 0.0),
          animate: MotionProps(x: 100.0),
          loop: true,
          transition: Transition(
            duration: Duration(milliseconds: 100),
            easing: .linear,
          ),
          child: SizedBox(width: 50, height: 50),
        ),
        delegate: CallbackLayoutDelegate((l) => renderedLayout = l),
      );

      view.mount(app, host: mockHost);
      view.renderer.reconcile();

      double getTranslation(Layout? l) => l?.transform?.storage[12] ?? 0.0;

      mockHost.pumpFrame(Duration.zero);
      view.renderer.reconcile();

      // At 50ms, x is 50.0
      mockHost.pumpFrame(const Duration(milliseconds: 50));
      view.renderer.reconcile();
      expect(getTranslation(renderedLayout), closeTo(50.0, 1e-2));

      // Trigger a re-render/re-evaluation while ticker is running (e.g. from
      // state update)
      view.renderer.reconcile();

      // At 100ms, it completes one pass and wraps back to 0.0 (initial)
      // instead of the intermediate 50.0
      mockHost.pumpFrame(const Duration(milliseconds: 100));
      view.renderer.reconcile();
      expect(getTranslation(renderedLayout), closeTo(0.0, 1e-2));
    });

    test('Timeline looping modulo-wraps playheadMs', () {
      final mockHost = MockHost();
      final view = mockHost.implicitView!;

      Layout? renderedLayout;
      final app = _TimelineLoopWrapper(
        loop: true,
        callback: (layout) => renderedLayout = layout,
      );

      view.mount(app, host: mockHost);
      view.renderer.reconcile();

      // Helper to extract translation value
      double getTranslation(Layout? l) => l?.transform?.storage[12] ?? 0.0;

      mockHost.pumpFrame(Duration.zero);
      view.renderer.reconcile();

      // At 50ms, x should be 50.0 (linear progress 0.5)
      mockHost.pumpFrame(const Duration(milliseconds: 50));
      view.renderer.reconcile();
      expect(getTranslation(renderedLayout), closeTo(50.0, 1e-2));

      // At 100ms, it wraps back to 0ms playhead => x should be 0.0
      mockHost.pumpFrame(const Duration(milliseconds: 100));
      view.renderer.reconcile();
      expect(getTranslation(renderedLayout), closeTo(0.0, 1e-2));

      // At 150ms, it wraps back to 50ms playhead => x should be 50.0 again
      mockHost.pumpFrame(const Duration(milliseconds: 150));
      view.renderer.reconcile();
      expect(getTranslation(renderedLayout), closeTo(50.0, 1e-2));
    });
  });

  group('API Ergonomics and Presets tests', () {
    test('MotionProps copyWith and presets', () {
      const p1 = MotionProps(x: 10.0, y: 20.0);
      final p2 = p1.copyWith(y: 30.0, scale: 1.5);
      expect(p2.x, equals(10.0));
      expect(p2.y, equals(30.0));
      expect(p2.scale, equals(1.5));

      expect(MotionProps.empty, equals(const MotionProps()));
      expect(MotionProps.identity.scale, equals(1.0));
      expect(MotionProps.identity.x, equals(0.0));
    });

    test('MotionProps dot-shorthand constructors', () {
      expect(const MotionProps.rotateZ(1.5).rotateZ, equals(1.5));
      expect(const MotionProps.xy(1.0, 2.0).x, equals(1.0));
      expect(const MotionProps.xy(1.0, 2.0).y, equals(2.0));
      expect(const MotionProps.size(100.0, 200.0).width, equals(100.0));
      expect(const MotionProps.size(100.0, 200.0).height, equals(200.0));
    });

    test('Spring and Transition presets', () {
      expect(Spring.wobbly.stiffness, equals(180.0));
      expect(Spring.wobbly.damping, equals(12.0));
      expect(Transition.wobbly.spring, equals(Spring.wobbly));

      final customSpringTransition = Transition.spring(preset: Spring.gentle);
      expect(customSpringTransition.spring, equals(Spring.gentle));
    });

    test('TimelineSequence direct MotionProps target support', () {
      final seq = TimelineSequence<Key>();
      seq.add(
        const .local('box'),
        target: const MotionProps(x: 100.0, y: 50.0),
        y: 60.0,
      );

      final step = seq.steps.first as TimelineStep;
      expect(step.target.x, equals(100.0));
      // Individual parameter overrides target property
      expect(step.target.y, equals(60.0));
    });
  });
}

class _StatefulMotionWrapper extends Component {
  final void Function(void Function(MotionProps), Layout?) callback;

  const _StatefulMotionWrapper(this.callback);

  @override
  Iterable<Component>? render() {
    final (animate, setAnimate) = useState(const MotionProps(x: 0.0));
    Layout? renderedLayout;

    callback(setAnimate, renderedLayout);

    return [
      Render(
        child: Motion(
          animate: animate,
          transition: const Transition(
            duration: Duration(milliseconds: 100),
            easing: .linear,
          ),
          child: const SizedBox(width: 50, height: 50),
        ),
        delegate: CallbackLayoutDelegate((l) {
          renderedLayout = l;
          callback(setAnimate, renderedLayout);
        }),
      ),
    ];
  }
}

class _PageA extends Component {
  final Component child;
  const _PageA({required this.child});
  @override
  Iterable<Component>? render() => [child];
}

class _PageB extends Component {
  final Component child;
  const _PageB({required this.child});
  @override
  Iterable<Component>? render() => [child];
}

class _PageSwapWrapper extends Component {
  final void Function(void Function()) callback;
  const _PageSwapWrapper(this.callback);

  @override
  Iterable<Component>? render() {
    final (showPageA, setShowPageA) = useState(true);
    callback(() => setShowPageA(false));

    if (showPageA) {
      return const [
        _PageA(
          child: Motion(
            key: .global('shared-element'),
            child: SizedBox(width: 50, height: 50),
          ),
        ),
      ];
    } else {
      return const [
        _PageB(
          child: Motion(
            key: .global('shared-element'),
            transition: Transition(
              duration: Duration(milliseconds: 100),
              easing: .linear,
            ),
            child: SizedBox(width: 100, height: 100),
          ),
        ),
      ];
    }
  }
}

class _StatefulLoopingMotionWrapper extends Component {
  final void Function(void Function(MotionProps, bool, bool), Layout?) callback;

  const _StatefulLoopingMotionWrapper(this.callback);

  @override
  Iterable<Component>? render() {
    final (state, setState) = useState((
      const MotionProps(x: 0.0),
      false,
      false,
    ));
    Layout? renderedLayout;

    callback((props, loop, alternate) {
      setState((props, loop, alternate));
    }, renderedLayout);

    return [
      Render(
        child: Motion(
          animate: state.$1,
          loop: state.$2,
          alternate: state.$3,
          transition: const Transition(
            duration: Duration(milliseconds: 100),
            easing: .linear,
          ),
          child: const SizedBox(width: 50, height: 50),
        ),
        delegate: CallbackLayoutDelegate((l) {
          renderedLayout = l;
          callback((props, loop, alternate) {
            setState((props, loop, alternate));
          }, renderedLayout);
        }),
      ),
    ];
  }
}

class _TimelineLoopWrapper extends Component {
  final bool loop;
  final Layout? Function(Layout?) callback;

  const _TimelineLoopWrapper({required this.loop, required this.callback});

  @override
  Iterable<Component>? render() {
    Layout? renderedLayout;

    return [
      Timeline(
        loop: loop,
        sequence: (seq) {
          seq.add(
            const .local('box'),
            x: 100.0,
            duration: const Duration(milliseconds: 100),
            easing: .linear,
            offset: const .absolute(0),
          );
        },
        child: Render(
          child: const Motion(
            key: .local('box'),
            child: SizedBox(width: 50, height: 50),
          ),
          delegate: CallbackLayoutDelegate((l) {
            renderedLayout = l;
            callback(renderedLayout);
          }),
        ),
      ),
    ];
  }
}

class CallbackLayoutDelegate extends LayoutDelegate {
  final void Function(Layout) onLayout;

  const CallbackLayoutDelegate(this.onLayout);

  @override
  Layout performLayout(BoxConstraints constraints, List<Layout> children) {
    final layout = children.isNotEmpty
        ? children.first
        : const Layout(size: ui.Size.zero);
    onLayout(layout);
    return layout;
  }
}

class _PageSwapLayoutDelegate extends LayoutDelegate {
  final void Function(Layout) onLayout;

  const _PageSwapLayoutDelegate(this.onLayout);

  @override
  Layout performLayout(BoxConstraints constraints, List<Layout> children) {
    final childLayout = children.first;
    final childWidth = childLayout.size.width;

    ui.Offset offset;
    if (childWidth == 50.0) {
      offset = const ui.Offset(20.0, 30.0);
    } else {
      offset = const ui.Offset(200.0, 300.0);
    }

    final renderedLayout = Layout(
      size: childLayout.size,
      offset: offset,
      children: [childLayout],
    );
    onLayout(renderedLayout);
    return renderedLayout;
  }
}
