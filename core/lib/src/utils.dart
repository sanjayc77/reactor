import 'dart:collection';
import 'dart:convert';
import 'component.dart';
import 'fiber.dart';
import 'builtins.dart';

/// A utility function to traverse the fiber tree.
///
/// It visits the [root] fiber first, then recursively visits all children,
/// and finally the `next` continuation if present.
/// Returns true if the complete walk completed, false if aborted by the
/// visitor.
bool walkFiber(Fiber root, bool Function(Fiber) visitor) {
  if (!visitor(root)) return false;

  for (final child in root.children) {
    if (!walkFiber(child, visitor)) return false;
  }

  final next = root.next;
  if (next != null) {
    if (!walkFiber(next, visitor)) return false;
  }
  return true;
}

/// Walks up the fiber tree from a starting fiber, executing the visitor.
/// Returns false if the visitor halts the walk early.
bool bubbleFiber(IFiber start, bool Function(IFiber) visitor) {
  IFiber? current = start;
  while (current != null) {
    if (!visitor(current)) {
      return false;
    }
    if (current is Fiber) {
      current = current.parent;
    } else {
      break;
    }
  }
  return true;
}

/// A debug-only wrapper around walkFiber that executes only in debug mode.
bool walkFiberDebug(Fiber root, bool Function(Fiber) visitor) {
  bool debugMode = false;
  assert(() {
    debugMode = true;
    return true;
  }());
  if (!debugMode) return true;
  return walkFiber(root, visitor);
}

/// Finds and returns the [Fiber] matching a specific ID under [root].
Fiber? findFiberWithId(Fiber root, int id) {
  Fiber? found;
  walkFiber(root, (fiber) {
    if (fiber.id == id) {
      found = fiber;
      return false; // Stop traversal
    }
    return true;
  });
  return found;
}

/// Finds and returns the first [Fiber] whose component has a matching
/// [key] under [root].
Fiber? findComponentWithKey(Fiber root, Key key) {
  Fiber? found;
  walkFiber(root, (fiber) {
    if (fiber.component.key == key) {
      found = fiber;
      return false; // Stop traversal
    }
    return true;
  });
  return found;
}

/// Generates a complete serialized JSON-compatible tree structure of the
/// fibers starting from [root].
Map<String, dynamic> snapshotFiberTree(Fiber root) {
  Map<String, dynamic> serialize(Fiber fiber) {
    final map = fiber.toDebugJSON();
    map['children'] = fiber.children.map(serialize).toList();
    if (fiber.next != null) {
      map['next'] = serialize(fiber.next!);
    } else {
      map['next'] = null;
    }
    return map;
  }

  return serialize(root);
}

/// Formats and returns the hierarchy as a clean ASCII tree structure.
String formatFiberTree(Fiber root) {
  final buffer = StringBuffer();
  void formatNode(Fiber fiber, String prefix, bool isLast) {
    final json = fiber.toDebugJSON();
    final componentJson = json['component'] as Map<String, dynamic>;
    final componentType = componentJson['type'];
    final keyVal = componentJson['key'];
    final keyStr = keyVal != 'null' ? ' (key: $keyVal)' : '';
    final dirtyStr = json['isDirty'] == true ? ' [dirty]' : '';

    // Print current node details
    final connector = isLast ? '└── ' : '├── ';
    final nodeInfo = '$componentType#${json['id']}$keyStr$dirtyStr';
    buffer.writeln('$prefix$connector$nodeInfo');

    // Print hooks details
    final hooksPrefix = '$prefix${isLast ? "    " : "│   "}';
    final hooksJsonStr = json['hooks'] as String;
    final hooksList = jsonDecode(hooksJsonStr) as List<dynamic>;
    for (int i = 0; i < hooksList.length; i++) {
      final h = hooksList[i] as Map<String, dynamic>;
      final typeStr = h['type'] ?? 'hook';
      final valStr = h['value'] ?? 'null';
      buffer.writeln('$hooksPrefix  ├── $typeStr#$i: $valStr');
    }

    // Recurse children
    final childPrefix = '$prefix${isLast ? "    " : "│   "}';
    for (int i = 0; i < fiber.children.length; i++) {
      final child = fiber.children[i];
      final lastChild = i == fiber.children.length - 1 && fiber.next == null;
      formatNode(child, childPrefix, lastChild);
    }

    // Print continuation/Resume node if present
    if (fiber.next != null) {
      formatNode(fiber.next!, childPrefix, true);
    }
  }

  formatNode(root, '', true);
  return buffer.toString();
}

/// Formats and logs the hierarchy to the console using a clean ASCII tree
/// structure.
void printFiberTree(Fiber root) {
  print(formatFiberTree(root));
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
  final List<Fiber> _resumes = [];
  int _minDepth = 0;
  int _length = 0;

  /// Returns true if the queue contains no elements.
  bool get isEmpty => _length == 0;

  /// Returns true if the queue contains at least one element.
  bool get isNotEmpty => _length > 0;

  /// The total number of elements currently in the queue.
  int get length => _length;

  /// Adds a [fiber] to the queue.
  void add(Fiber fiber) {
    _length++;

    if (fiber.component is Resume) {
      _resumes.add(fiber);
      return;
    }

    final depth = fiber.depth;
    while (_buckets.length <= depth) {
      _buckets.add(null);
    }
    _buckets[depth] ??= Queue<Fiber>();
    _buckets[depth]!.add(fiber);

    if (depth < _minDepth) {
      _minDepth = depth;
    }
  }

  /// Removes and returns the topologically next fiber in the queue.
  ///
  /// Throws a [StateError] if the queue is empty.
  Fiber removeFirst() {
    if (isEmpty) throw StateError("No elements in queue");

    // 1. Process normal downward fibers first (shallower first)
    if (_length > _resumes.length) {
      while (_minDepth < _buckets.length) {
        final bucket = _buckets[_minDepth];
        if (bucket != null && bucket.isNotEmpty) {
          final fiber = bucket.removeFirst();
          _length--;
          return fiber;
        }
        _minDepth++;
      }
    }

    // 2. Process Resume upward continuations (deepest first)
    if (_resumes.isNotEmpty) {
      int deepestIndex = 0;
      for (int i = 1; i < _resumes.length; i++) {
        if (_resumes[i].depth > _resumes[deepestIndex].depth) {
          deepestIndex = i;
        }
      }
      final fiber = _resumes.removeAt(deepestIndex);
      _length--;
      return fiber;
    }

    throw StateError("Queue is empty but length was $_length");
  }

  /// Clears all elements from the queue.
  void clear() {
    _buckets.clear();
    _resumes.clear();
    _minDepth = 0;
    _length = 0;
  }

  /// Returns all fibers in the queue.
  List<Fiber> get toList {
    final list = <Fiber>[];
    for (final bucket in _buckets) {
      if (bucket != null) {
        list.addAll(bucket);
      }
    }
    list.addAll(_resumes);
    return list;
  }
}
