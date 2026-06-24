import 'package:reactor_core/reactor_core.dart';
import 'package:test/test.dart';

// Helper to track renders
final List<String> logs = [];

class Leaf extends Component {
  final dynamic value;
  const Leaf(this.value);
  @override
  render() => null;
}

class Counter extends Component {
  const Counter();

  @override
  render() {
    final (count, setCount) = useState(0);

    logs.add('Render: $count');

    // Expose setter for testing via a "prop" hack or global if needed,
    // but here we'll just return a component that we can "find" if we had a
    // finder. Since we don't, we'll use a globally accessible callback
    // mechanism for this test.
    if (count == 0) {
      // Trigger update immediately after first render for testing purposes
      // In reality, this would be an event handler.
      // We can't call it purely synchronously inside render or we loop.
      // So we'll assign it to a global to call it from the test.
      testSetState = setCount;
    }

    return Leaf(count);
  }
}

// Global hook accessor for testing
late void Function(int) testSetState;

class EffectTest extends Component {
  const EffectTest();

  @override
  render() {
    final (count, setCount) = useState(0);

    useEffect(() {
      logs.add('Effect: $count');
      return () {
        logs.add('Cleanup: $count');
      };
    }, [count]);

    testSetState = setCount;

    logs.add('Render: $count');
    return Leaf(count);
  }
}

class TrailingConditional extends Component {
  final void Function(void Function(bool)) onMount;
  const TrailingConditional(this.onMount);

  @override
  render() {
    final (showHook, setShowHook) = useState(true);
    // Expose setter to test
    useEffect(() {
      onMount(setShowHook);
      return null;
    }, []);

    logs.add('Render: showHook=$showHook');
    if (showHook) {
      useEffect(() {
        logs.add('Effect: Conditional');
        return () => logs.add('Cleanup: Conditional');
      }, []);
    }
    return const Leaf('trailing');
  }
}

class ShiftingLoop extends Component {
  final void Function(void Function(int)) onMount;
  const ShiftingLoop(this.onMount);

  @override
  render() {
    final (count, setCount) = useState(3);
    useEffect(() {
      onMount(setCount);
      return null;
    }, []);

    logs.add('Render: count=$count');
    for (var i = 0; i < count; i++) {
      useState(i);
    }
    return const Leaf('loop');
  }
}

class Breakage extends Component {
  final void Function(void Function(bool)) onMount;
  const Breakage(this.onMount);

  @override
  render() {
    final (skipFirst, setSkipFirst) = useState(false);
    useEffect(() {
      onMount(setSkipFirst);
      return null;
    }, []);

    if (!skipFirst) {
      useState('first');
    }
    final (second, _) = useState('second');
    logs.add('Second: $second');
    return const Leaf('breakage');
  }
}

void main() {
  setUp(() {
    logs.clear();
  });

  test('useState re-renders component', () {
    reconcile(const Counter());

    expect(logs, ['Render: 0']);

    // Trigger update
    testSetState(1);

    expect(logs, ['Render: 0', 'Render: 1']);

    // Trigger update again
    testSetState(2);
    expect(logs, ['Render: 0', 'Render: 1', 'Render: 2']);
  });

  test('useEffect runs on mount and update with cleanup', () {
    reconcile(const EffectTest());

    // Initial render: Render run, then Effect run
    expect(logs, ['Render: 0', 'Effect: 0']);

    logs.clear();
    testSetState(1);

    // Update: Render 1, Cleanup 0, Effect 1
    expect(logs, ['Render: 1', 'Cleanup: 0', 'Effect: 1']);
  });

  test('trailing conditional cleanup', () {
    late void Function(bool) setShowHook;
    reconcile(TrailingConditional((setter) => setShowHook = setter));
    expect(logs, ['Render: showHook=true', 'Effect: Conditional']);

    logs.clear();
    setShowHook(false);
    // Should render, and then trigger cleanup of the "unclaimed" hook at
    // index 2.
    // Index 0: useState(showHook), Index 1: useEffect(onMount),
    // Index 2: useEffect(Conditional).
    expect(logs, ['Render: showHook=false', 'Cleanup: Conditional']);
  });

  test('shrinking loop cleanup', () {
    late void Function(int) setCount;
    reconcile(ShiftingLoop((setter) => setCount = setter));
    expect(logs, ['Render: count=3']);

    logs.clear();
    setCount(1);
    // Extra hooks at indices 3 and 4 should be cleaned up
    expect(logs, ['Render: count=1']);
  });

  test(
    'demonstrate index shift breakage (known limitation of positional hooks)',
    () {
      late void Function(bool) setSkipFirst;
      reconcile(Breakage((setter) => setSkipFirst = setter));
      expect(logs, ['Second: second']);

      logs.clear();
      setSkipFirst(true);
      // Index 0: useState(skipFirst)
      // Index 1: useEffect(onMount)
      // Index 2: useState('first') -> SKIPPED
      // Index 3: useState('second') -> Now gets index 2!
      // Alternate at index 2 was 'first', so second gets state 'first'.
      expect(logs, ['Second: first']);
    },
  );

  test('useReducer manages state updates and maintains stable '
      'dispatch reference', () {
    late void Function(CounterAction) testDispatch;
    late void Function(CounterAction) secondDispatch;
    final stateLogs = <int>[];

    final reconciler = reconcile(
      ReducerCounterApp(
        onRender: (state, dispatch) {
          stateLogs.add(state);
          testDispatch = dispatch;
        },
      ),
    );

    expect(stateLogs, [0]);

    // Dispatch Increment
    testDispatch(Increment());
    expect(stateLogs, [0, 1]);

    // Update parent to force a re-render of ReducerCounterApp and capture
    // dispatch again
    reconciler.update(
      ReducerCounterApp(
        onRender: (state, dispatch) {
          stateLogs.add(state);
          secondDispatch = dispatch;
        },
      ),
    );

    // Verify dispatch reference remains stable (identical)
    expect(identical(testDispatch, secondDispatch), isTrue);

    // Dispatch Decrement
    secondDispatch(Decrement());
    // Note: 1 is logged again because reconciler.update ran, then 0 is logged
    // after Decrement.
    expect(stateLogs, [0, 1, 1, 0]);
  });

  group('useOne hook', () {
    test('memoizes values and re-evaluates only when dependency changes', () {
      final reconciler = reconcile(
        // ignore: prefer_const_constructors
        UseOneTestComponent(
          dependency: 'A',
          hookCaller: <T>(factory, dep) => useOne<T>(factory, dep),
        ),
      );

      expect(logs, ['Factory run', 'Render: val-A', 'Leaf: val-A']);
      logs.clear();

      // Update with same dependency (hook memoizes, but render runs because
      // component is not const/props-equal)
      reconciler.update(
        // ignore: prefer_const_constructors
        UseOneTestComponent(
          dependency: 'A',
          hookCaller: <T>(factory, dep) => useOne<T>(factory, dep),
        ),
      );
      reconciler.reconcile();

      // No factory runs. Render runs, but Leaf is bailed out because
      // its prop (val-A) is equal.
      expect(logs, ['Render: val-A']);
      logs.clear();

      // Update with new dependency
      reconciler.update(
        // ignore: prefer_const_constructors
        UseOneTestComponent(
          dependency: 'B',
          hookCaller: <T>(factory, dep) => useOne<T>(factory, dep),
        ),
      );
      reconciler.reconcile();

      // Factory runs, render runs, and Leaf runs because its prop changed
      // to val-B.
      expect(logs, ['Factory run', 'Render: val-B', 'Leaf: val-B']);
    });
  });

  group('useVersion hook', () {
    test('increments version only when value changes', () {
      final reconciler = reconcile(
        // ignore: prefer_const_constructors
        UseVersionTestComponent(value: 'A'),
      );

      expect(logs, ['Render: 0', 'Leaf: 0']);
      logs.clear();

      // Update with same value (not const component)
      reconciler.update(
        // ignore: prefer_const_constructors
        UseVersionTestComponent(value: 'A'),
      );
      reconciler.reconcile();

      // Render runs, version remains 0. Leaf is bailed out because
      // its prop is still 0.
      expect(logs, ['Render: 0']);
      logs.clear();

      // Update with new value
      reconciler.update(
        // ignore: prefer_const_constructors
        UseVersionTestComponent(value: 'B'),
      );
      reconciler.reconcile();

      // Version increments to 1. Render runs, Leaf runs because
      // its prop changed to 1.
      expect(logs, ['Render: 1', 'Leaf: 1']);
    });
  });

  group('useCounter hook', () {
    test('increments counter and maintains stable increment callback', () {
      final counts = <int>[];
      late void Function() incrementCallback;
      late void Function() incrementCallback2;

      final reconciler = reconcile(
        UseCounterTestComponent(
          initialValue: 5,
          onRender: (count, increment) {
            counts.add(count);
            incrementCallback = increment;
          },
        ),
      );

      expect(counts, [5]);

      incrementCallback();
      expect(counts, [5, 6]);

      // Re-render to obtain a new reference of increment callback
      reconciler.update(
        UseCounterTestComponent(
          initialValue: 5,
          onRender: (count, increment) {
            counts.add(count);
            incrementCallback2 = increment;
          },
        ),
      );
      reconciler.reconcile();

      expect(counts, [5, 6, 6]);
      expect(identical(incrementCallback, incrementCallback2), isTrue);

      incrementCallback2();
      expect(counts, [5, 6, 6, 7]);
    });
  });
}

sealed class CounterAction {}

class Increment extends CounterAction {}

class Decrement extends CounterAction {}

class ReducerCounterApp extends Component {
  final void Function(int, void Function(CounterAction)) onRender;

  const ReducerCounterApp({required this.onRender});

  @override
  get props => (onRender,);

  @override
  render() {
    final (state, dispatch) = useReducer<int, CounterAction>(
      (state, action) => switch (action) {
        Increment() => state + 1,
        Decrement() => state - 1,
      },
      0,
    );

    onRender(state, dispatch);
    return Leaf(state);
  }
}

class LogLeaf extends Component {
  final dynamic value;
  const LogLeaf(this.value);

  @override
  get props => (value,);

  @override
  render() {
    logs.add('Leaf: $value');
    return null;
  }
}

// We do NOT override props here so that it always re-renders when updated
// from the outside, allowing us to test hook changes.
class UseOneTestComponent extends Component {
  final Object dependency;
  final T Function<T>(T Function() factory, Object? dep) hookCaller;

  const UseOneTestComponent({
    required this.dependency,
    required this.hookCaller,
  });

  @override
  Iterable<Component>? render() {
    final value = hookCaller(() {
      logs.add('Factory run');
      return 'val-${dependency.toString()}';
    }, dependency);

    logs.add('Render: $value');
    return LogLeaf(value);
  }
}

// We do NOT override props here so that it always re-renders on update.
class UseVersionTestComponent extends Component {
  final Object value;

  const UseVersionTestComponent({required this.value});

  @override
  Iterable<Component>? render() {
    final version = useVersion(value);
    logs.add('Render: $version');
    return LogLeaf(version);
  }
}

class UseCounterTestComponent extends Component {
  final void Function(int, void Function()) onRender;
  final int initialValue;

  const UseCounterTestComponent({
    required this.onRender,
    this.initialValue = 0,
  });

  @override
  get props => (onRender, initialValue);

  @override
  Iterable<Component>? render() {
    final (count, increment) = useCounter(initialValue);
    onRender(count, increment);
    return Leaf(count);
  }
}
