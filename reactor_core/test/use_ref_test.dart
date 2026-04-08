import 'package:reactor_core/reactor_core.dart';
import 'package:reactor_core/src/reconciler.dart';
import 'package:test/test.dart';

import 'utils.dart';

void main() {
  group('useRef', () {
    test('initializes with value and persists across renders', () {
      Ref<int>? ref;
      int renderCount = 0;

      Null componentFn(data) {
        renderCount++;
        ref = useRef(100);
        return null;
      }

      final reconciler = Reconciler();

      // Render 1
      reconciler.reconcile(TestComponent(componentFn, {'step': 1}));
      expect(ref?.value, 100);
      final refInstance1 = ref;

      // Render 2 (Force update via component change)
      reconciler.reconcile(TestComponent(componentFn, {'step': 2}));

      expect(renderCount, 2);
      expect(ref?.value, 100);
      expect(identical(ref, refInstance1), isTrue);
    });

    test('value is mutable and does not trigger re-render', () {
      Ref<int>? ref;
      int renderCount = 0;

      Null componentFn(data) {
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
  });
}
