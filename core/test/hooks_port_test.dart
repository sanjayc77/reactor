import 'package:reactor_core/reactor_core.dart';
import 'package:test/test.dart';
import 'utils.dart';

void main() {
  group('Hooks Port', () {
    test('holds state (useState)', () {
      double? captured;
      reconcile(
        TestComponent((_) {
          final (foo, _) = useState(0.5);
          captured = foo;
          return null;
        }),
      );

      expect(captured, 0.5);
    });

    test('holds memoized value (useMemo)', () {
      int renders = 0;
      double? memoValue;
      void Function(int) setTrigger = (_) {};

      reconcile(
        TestComponent((_) {
          renders++;
          final (count, setCount) = useState(0);
          setTrigger = setCount;

          memoValue = useMemo(() => double.parse(renders.toString()) * 1.5, [
            count < 2,
          ]);
          return null;
        }),
      );

      expect(memoValue, 1.5);
      expect(renders, 1);

      // 1. Update with same dependency result (count < 2 is still true)
      setTrigger(1);
      expect(renders, 2);
      expect(memoValue, 1.5); // Should NOT change

      // 2. Update with different dependency result (count < 2 is now false)
      setTrigger(2);
      expect(renders, 3);
      expect(memoValue, 4.5); // Should change (3 * 1.5)
    });

    test('holds memoized callback (useCallback)', () {
      int renders = 0;
      late Function callback;
      void Function(int) setTrigger = (_) {};

      reconcile(
        TestComponent((_) {
          renders++;
          final (count, setCount) = useState(0);
          setTrigger = setCount;

          callback = useCallback(() => count, [count < 2]);
          return null;
        }),
      );

      final cb1 = callback;

      // 1. Update with same dependency result
      setTrigger(1);
      expect(renders, 2);
      expect(callback, same(cb1));

      // 2. Update with different dependency result
      setTrigger(2);
      expect(renders, 3);
      expect(callback, isNot(same(cb1)));
    });

    test('manages a dependent resource (useResource)', () {
      int allocated = 0;
      int disposed = 0;
      void Function(int) setTrigger = (_) {};

      final component = TestComponent((_) {
        final (count, setCount) = useState(0);
        setTrigger = setCount;

        useResource((dispose) {
          allocated++;
          dispose(() => disposed++);
          return null;
        }, [count < 2]);

        return null;
      });

      reconcile(component);

      expect(allocated, 1);
      expect(disposed, 0);

      // 1. Update with same dependency -> No re-allocation
      setTrigger(1);
      expect(allocated, 1);
      expect(disposed, 0);

      // 2. Update with different dependency -> Dispose and re-allocate
      setTrigger(2);
      expect(allocated, 2);
      expect(disposed, 1);
    });
  });
}

class Leaf extends Component {
  final dynamic value;
  const Leaf(this.value);
  @override
  Iterable<Component>? render() => null;
}
