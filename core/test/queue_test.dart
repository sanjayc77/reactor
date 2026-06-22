import 'package:test/test.dart';
import 'package:reactor_core/src/fiber.dart';
import 'package:reactor_core/src/utils.dart';
import 'package:reactor_core/src/reconciler.dart';
import 'utils.dart';

void main() {
  group('BucketQueue (Topological Sort)', () {
    final component = TestComponent((_) => null);

    final dummyReconciler = Reconciler(component, (_) {});

    Fiber createFiber({
      required int id,
      Fiber? parent,
      int index = 0,
      bool isNext = false,
    }) {
      final f = Fiber(
        id: id,
        component: component,
        reconciler: parent?.reconciler ?? dummyReconciler,
        parent: parent,
      );
      f.index = index;
      if (parent != null) {
        if (isNext) {
          parent.next = f;
        } else {
          parent.children.add(f);
        }
      }
      return f;
    }

    test('Orders fibers by depth (shallowest first)', () {
      // Tree: f1 (depth 0) -> f2 (depth 1) -> f3 (depth 2)
      final f1 = createFiber(id: 1);
      final f2 = createFiber(id: 2, parent: f1);
      final f3 = createFiber(id: 3, parent: f2);

      final queue = BucketQueue();
      queue.add(f3);
      queue.add(f2);
      queue.add(f1);

      expect(queue.length, equals(3));
      expect(queue.removeFirst(), equals(f1)); // depth 0
      expect(queue.removeFirst(), equals(f2)); // depth 1
      expect(queue.removeFirst(), equals(f3)); // depth 2
      expect(queue.isEmpty, isTrue);
    });

    test('Orders sibling fibers at the same depth in FIFO order', () {
      // Sibling fibers under f1 (all at depth 1)
      final f1 = createFiber(id: 1);
      final s1 = createFiber(id: 2, parent: f1, index: 0);
      final s2 = createFiber(id: 3, parent: f1, index: 1);
      final s3 = createFiber(id: 4, parent: f1, index: 2);

      // Insertion order: s2, then s1, then s3
      final queue = BucketQueue();
      queue.add(s2);
      queue.add(s1);
      queue.add(s3);

      expect(queue.removeFirst(), equals(s2));
      expect(queue.removeFirst(), equals(s1));
      expect(queue.removeFirst(), equals(s3));
      expect(queue.isEmpty, isTrue);
    });

    test('Orders continuation next fiber in FIFO order among siblings', () {
      final root = createFiber(id: 1);
      final child = createFiber(id: 2, parent: root, index: 0);
      final nextContinuation = createFiber(id: 3, parent: root, isNext: true);

      // Normally, child is scheduled, executes, and then next is scheduled.
      final queue = BucketQueue();
      queue.add(child);
      queue.add(nextContinuation);

      expect(queue.removeFirst(), equals(child));
      expect(queue.removeFirst(), equals(nextContinuation));
    });

    test('Handles clear and isEmpty/isNotEmpty states', () {
      final f1 = createFiber(id: 1);
      final f2 = createFiber(id: 2, parent: f1);

      final queue = BucketQueue();
      expect(queue.isEmpty, isTrue);
      expect(queue.isNotEmpty, isFalse);

      queue.add(f1);
      queue.add(f2);
      expect(queue.isEmpty, isFalse);
      expect(queue.isNotEmpty, isTrue);
      expect(queue.length, equals(2));

      queue.clear();
      expect(queue.isEmpty, isTrue);
      expect(queue.length, equals(0));
    });

    test('Throws StateError when removing from an empty queue', () {
      final queue = BucketQueue();
      expect(() => queue.removeFirst(), throwsStateError);
    });
  });
}
