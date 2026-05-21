import 'dart:collection';
import 'fiber.dart';

/// A utility function to traverse the fiber tree.
///
/// It visits the [root] fiber first, then recursively visits all children,
/// and finally the `next` continuation if present.
void walkFiber(Fiber root, void Function(Fiber) visitor) {
  visitor(root);

  for (final child in root.children) {
    walkFiber(child, visitor);
  }

  final next = root.next;
  if (next != null) {
    walkFiber(next, visitor);
  }
}

/// A priority queue that buckets [Fiber] objects by their depth.
///
/// Within each depth bucket, fibers are processed in FIFO (first-in,
/// first-out) order.
/// This guarantees that ancestor fibers are processed before their descendants,
/// and sibling children are processed before sibling continuations, ensuring a
/// topologically correct and stable reconciliation order.
class BucketQueue {
  final List<Queue<Fiber>?> _buckets = [];
  int _minDepth = 0;
  int _length = 0;

  bool get isEmpty => _length == 0;
  bool get isNotEmpty => _length > 0;
  int get length => _length;

  /// Adds a [fiber] to the queue.
  void add(Fiber fiber) {
    final depth = fiber.depth;
    while (_buckets.length <= depth) {
      _buckets.add(null);
    }
    _buckets[depth] ??= Queue<Fiber>();
    _buckets[depth]!.add(fiber);
    _length++;

    if (depth < _minDepth) {
      _minDepth = depth;
    }
  }

  /// Removes and returns the shallowest fiber in the queue.
  ///
  /// Throws a [StateError] if the queue is empty.
  Fiber removeFirst() {
    if (isEmpty) throw StateError("No elements in queue");

    while (_minDepth < _buckets.length) {
      final bucket = _buckets[_minDepth];
      if (bucket != null && bucket.isNotEmpty) {
        final fiber = bucket.removeFirst();
        _length--;
        return fiber;
      }
      _minDepth++;
    }
    throw StateError("Queue is empty but length was $_length");
  }

  /// Clears all elements from the queue.
  void clear() {
    _buckets.clear();
    _minDepth = 0;
    _length = 0;
  }
}
