import 'package:reactor_core/reactor_core.dart';
import 'package:test/test.dart';

void Function(int) setCounter1 = (_) {};
void Function(int) setCounter2 = (_) {};

final List<String> logs = [];

class Counter extends Component {
  final String name;
  final void Function(void Function(int)) onMount;

  const Counter(this.name, this.onMount);

  @override
  Iterable<Component>? render() {
    final (count, setCount) = useState(0);

    useEffect(() {
      onMount(setCount);
      return null;
    }, []);

    logs.add('$name: $count');
    return null;
  }
}

class SimpleCounter extends Component {
  const SimpleCounter();

  @override
  render() => null;
}

void main() {
  group('Reconciler', () {
    setUp(() {
      logs.clear();
      setCounter1 = (_) {};
      setCounter2 = (_) {};
    });

    test('Can render a component tree without crashing', () {
      reconcile(const SimpleCounter());
    });

    test('Can reconcile multiple independent trees', () {
      // Mount first tree
      reconcile(Counter('App1', (fn) => setCounter1 = fn));
      expect(logs, ['App1: 0']);

      logs.clear();

      // Mount second tree
      reconcile(Counter('App2', (fn) => setCounter2 = fn));
      expect(logs, ['App2: 0']);

      logs.clear();

      // Update first tree
      setCounter1(1);
      expect(logs, ['App1: 1']);

      logs.clear();

      // Update second tree
      setCounter2(2);
      expect(logs, ['App2: 2']);
    });
  });
}
