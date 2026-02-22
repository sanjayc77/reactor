import 'package:reactor_core/reactor_core.dart';
import 'package:reactor_core/src/reconciler.dart';
import 'package:test/test.dart';

import 'utils.dart';

void main() {
  group('useRef', () {
    test('initializes with value and persists across renders', () {
      Ref<int>? ref;
      int renderCount = 0;

      Null componentFn(props) {
        renderCount++;
        ref = useRef(100);
        return null;
      }

      final reconciler = Reconciler();

      // Render 1
      reconciler.reconcile(TestComponent(componentFn, {'step': 1}));
      expect(ref?.value, 100);
      final refInstance1 = ref;

      // Render 2 (Force update via props change)
      reconciler.reconcile(TestComponent(componentFn, {'step': 2}));

      expect(renderCount, 2);
      expect(ref?.value, 100);
      expect(identical(ref, refInstance1), isTrue);
    });

    test('value is mutable and does not trigger re-render', () {
      Ref<int>? ref;
      int renderCount = 0;

      Null componentFn(props) {
        renderCount++;
        ref = useRef(0);
        return null;
      }

      final reconciler = Reconciler();
      reconciler.reconcile(TestComponent(componentFn));
      expect(renderCount, 1);

      ref!.value = 10;
      expect(ref!.value, 10);

      // Should NOT have triggered a re-render
      expect(renderCount, 1);

      // Re-render explicitly
      reconciler.reconcile(TestComponent(componentFn));
      expect(renderCount, 2);
      expect(ref!.value, 10); // Value persisted
    });

    test('supports keyed refs (different keys = different state)', () {
      Ref<String>? refA;
      Ref<String>? refB;

      Null componentFn(props) {
        refA = useRef('A', id: 'keyA');
        refB = useRef('B', id: 'keyB');
        return null;
      }

      final reconciler = Reconciler();
      reconciler.reconcile(TestComponent(componentFn));

      expect(refA!.value, 'A');
      expect(refB!.value, 'B');

      refA!.value = 'A_modified';
      refB!.value = 'B_modified';

      // Re-render
      reconciler.reconcile(TestComponent(componentFn));
      expect(refA!.value, 'A_modified');
      expect(refB!.value, 'B_modified');
    });

    test('swapping keys preserves state attached to keys', () {
      Ref<String>? firstRef;
      Ref<String>? secondRef;

      Null componentFn(props) {
        final swapped = props['swapped'] as bool;
        if (!swapped) {
          firstRef = useRef('A', id: 'keyA');
          secondRef = useRef('B', id: 'keyB');
        } else {
          // Swap order of calls
          secondRef = useRef('B_init_ignored', id: 'keyB');
          firstRef = useRef('A_init_ignored', id: 'keyA');
        }
        return null;
      }

      final reconciler = Reconciler();

      // 1. Initial Render
      reconciler.reconcile(TestComponent(componentFn, {'swapped': false}));

      firstRef!.value = 'A_mutated';
      secondRef!.value = 'B_mutated';

      // 2. Swapped Render
      reconciler.reconcile(TestComponent(componentFn, {'swapped': true}));

      // Even though call order changed, values should be stable by key
      expect(firstRef!.value, 'A_mutated');
      expect(secondRef!.value, 'B_mutated');
    });
  });
}
