import 'package:reactor/reactor.dart';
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
    // but here we'll just return a component that we can "find" if we had a finder.
    // Since we don't, we'll use a globally accessible callback mechanism for this test.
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

void main() {
  setUp(() {
    logs.clear();
  });

  test('useState re-renders component', () {
    render(const Counter());

    expect(logs, ['Render: 0']);

    // Trigger update
    testSetState(1);

    expect(logs, ['Render: 0', 'Render: 1']);

    // Trigger update again
    testSetState(2);
    expect(logs, ['Render: 0', 'Render: 1', 'Render: 2']);
  });

  test('useEffect runs on mount and update with cleanup', () {
    render(const EffectTest());

    // Initial render: Render run, then Effect run
    // Note: Effect runs during commit, which happens after render loop.
    expect(logs, ['Render: 0', 'Effect: 0']);

    logs.clear();
    testSetState(1);

    // Update: Render 1, Cleanup 0, Effect 1
    expect(logs, ['Render: 1', 'Cleanup: 0', 'Effect: 1']);
  });
}
