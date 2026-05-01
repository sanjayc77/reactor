import 'dart:collection';
import 'package:test/test.dart';
import 'package:reactor_core/src/fiber.dart';
import 'utils.dart';

void main() {
  group('Fiber Queue (Topological Sort)', () {
    final component = TestComponent((_) => null);

    Fiber createFiber({
      required int id,
      Fiber? parent,
      int index = 0,
      bool isNext = false,
    }) {
      final f = Fiber(id: id, component: component, parent: parent);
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

    test('Orders fibers in tree order (DFS Pre-order)', () {
      // Tree structure:
      // f1 (root)
      //   f2 (child 0)
      //     f4 (child 0.0)
      //   f3 (child 1)
      //   f5 (next)

      final f1 = createFiber(id: 1);
      final f2 = createFiber(id: 2, parent: f1, index: 0);
      final f3 = createFiber(id: 3, parent: f1, index: 1);
      final f4 = createFiber(id: 4, parent: f2, index: 0);
      final f5 = createFiber(id: 5, parent: f1, isNext: true);

      final expectedOrder = [f1, f2, f4, f3, f5];

      // Test with multiple insertion permutations to ensure SplayTreeSet re-orders correctly
      final permutations = [
        [f5, f4, f3, f2, f1],
        [f1, f2, f3, f4, f5],
        [f3, f1, f5, f2, f4],
      ];

      for (var p in permutations) {
        final queue = SplayTreeSet<Fiber>();
        queue.addAll(p);
        expect(queue.toList(), equals(expectedOrder),
            reason: 'Failed with permutation: ${p.map((f) => f.id).toList()}');
      }
    });

    test('Orders siblings by index', () {
      final root = createFiber(id: 1);
      final s1 = createFiber(id: 3, parent: root, index: 0);
      final s2 = createFiber(id: 2, parent: root, index: 1);
      final s3 = createFiber(id: 4, parent: root, index: 2);

      final queue = SplayTreeSet<Fiber>();
      queue.add(s2);
      queue.add(s1);
      queue.add(s3);

      expect(queue.toList(), equals([s1, s2, s3]));
    });

    test('Orders next after children', () {
      final root = createFiber(id: 1);
      final c1 = createFiber(id: 2, parent: root, index: 0);
      final n1 = createFiber(id: 3, parent: root, isNext: true);

      final queue = SplayTreeSet<Fiber>();
      queue.add(n1);
      queue.add(c1);

      expect(queue.toList(), equals([c1, n1]));
    });

    test('Handles multiple levels and continuations', () {
      // f1
      //   f2
      //     f3 (next)
      //   f4 (next)
      
      final f1 = createFiber(id: 1);
      final f2 = createFiber(id: 2, parent: f1, index: 0);
      final f3 = createFiber(id: 3, parent: f2, isNext: true);
      final f4 = createFiber(id: 4, parent: f1, isNext: true);
      
      final queue = SplayTreeSet<Fiber>();
      queue.addAll([f4, f3, f2, f1]);
      
      expect(queue.toList(), equals([f1, f2, f3, f4]));
    });

    test('Removes fibers correctly', () {
      final f1 = createFiber(id: 1);
      final f2 = createFiber(id: 2, parent: f1);
      
      final queue = SplayTreeSet<Fiber>();
      queue.add(f1);
      queue.add(f2);
      
      expect(queue.length, 2);
      queue.remove(f1);
      expect(queue.length, 1);
      expect(queue.first, f2);
    });

    test('Re-ordering works after manual re-insertion', () {
      final f1 = createFiber(id: 1);
      final f2 = createFiber(id: 2, parent: f1, index: 0);
      final f3 = createFiber(id: 3, parent: f1, index: 1);
      
      final queue = SplayTreeSet<Fiber>();
      queue.addAll([f2, f3]);
      expect(queue.toList(), [f2, f3]);
      
      // Swap indices
      f2.index = 1;
      f3.index = 0;
      
      // SplayTreeSet is now inconsistent. We must re-add.
      final items = queue.toList();
      queue.clear();
      queue.addAll(items);
      
      expect(queue.toList(), [f3, f2]);
    });
  });
}
