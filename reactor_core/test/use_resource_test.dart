import 'package:reactor_core/reactor_core.dart';
import 'package:reactor_core/src/reconciler.dart';
import 'package:test/test.dart';

import 'utils.dart';

class MockResource {
  bool disposed = false;
  void dispose() => disposed = true;
}

void main() {
  group('useResource', () {
    test('creates resource synchronously on first render', () {
      MockResource? resource;

      final component = TestComponent((props) {
        resource = useResource((onDispose) {
          return MockResource();
        }, []);
        return null;
      });

      final reconciler = Reconciler();
      reconciler.reconcile(component);

      expect(resource, isNotNull);
      expect(resource!.disposed, isFalse);
    });

    test('cleans up resource on unmount', () {
      MockResource? resource;

      final component = TestComponent((props) {
        resource = useResource((onDispose) {
          final res = MockResource();
          onDispose(() {
            res.dispose();
          });
          return res;
        }, []);
        return null;
      });

      final reconciler = Reconciler();
      final wrapper = TestWrapper(component);
      reconciler.reconcile(wrapper); // Mount

      expect(resource!.disposed, isFalse);

      reconciler.reconcile(const TestWrapper(null)); // Unmount child
      expect(resource!.disposed, isTrue);
    });

    test('re-creates resource when dependencies change', () {
      MockResource? validResource;
      int createCount = 0;

      Null componentFn(props) {
        final int deps = props['deps'];
        validResource = useResource((onDispose) {
          createCount++;
          final res = MockResource();
          onDispose(() => res.dispose());
          return res;
        }, [deps]);
        return null;
      }

      final reconciler = Reconciler();

      // 1. Initial Render
      reconciler.reconcile(TestComponent(componentFn, {'deps': 1}));

      final res1 = validResource;
      expect(createCount, 1);
      expect(res1!.disposed, isFalse);

      // 2. Stable Render (Same deps)
      reconciler.reconcile(TestComponent(componentFn, {'deps': 1}));

      expect(createCount, 1);
      expect(identical(validResource, res1), isTrue);

      // 3. Changed Deps
      reconciler.reconcile(TestComponent(componentFn, {'deps': 2}));

      expect(createCount, 2);
      expect(res1.disposed, isTrue); // Old one disposed
      expect(identical(validResource, res1), isFalse); // New one created
      expect(validResource!.disposed, isFalse);
    });

    test('supports keyed resources', () {
      MockResource? resA;
      MockResource? resB;

      Null componentFn(props) {
        final swapped = props['swapped'] as bool;

        if (!swapped) {
          resA = useResource((d) {
            final r = MockResource();
            d(() => r.dispose());
            return r;
          }, [], id: 'A');

          resB = useResource((d) {
            final r = MockResource();
            d(() => r.dispose());
            return r;
          }, [], id: 'B');
        } else {
          // Swap call order
          resB = useResource((d) {
            final r = MockResource();
            d(() => r.dispose());
            return r;
          }, [], id: 'B');

          resA = useResource((d) {
            final r = MockResource();
            d(() => r.dispose());
            return r;
          }, [], id: 'A');
        }
        return null;
      }

      final reconciler = Reconciler();
      reconciler.reconcile(TestComponent(componentFn, {'swapped': false}));

      final firstA = resA;
      final firstB = resB;

      reconciler.reconcile(TestComponent(componentFn, {'swapped': true}));

      expect(identical(resA, firstA), isTrue);
      expect(identical(resB, firstB), isTrue);
      expect(resA!.disposed, isFalse);
      expect(resB!.disposed, isFalse);
    });
  });
}

class TestWrapper extends Component {
  final Component? child;
  const TestWrapper(this.child);

  @override
  Iterable<Component>? render() {
    return child == null ? null : [child!];
  }
}
