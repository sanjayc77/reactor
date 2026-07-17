import 'dart:convert';
import 'component.dart';
import 'fiber.dart';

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

/// A priority queue that maintains [Fiber] objects in topologically correct
/// order using [Fiber.compareTo].
///
/// This ensures ancestor fibers are processed before descendants, siblings
/// before continuations, and Resume fibers after all descendants of their
/// Gather boundary — all derived from a single source of truth.
class FiberQueue {
  final List<Fiber> _queue = [];

  /// Returns true if the queue contains no elements.
  bool get isEmpty => _queue.isEmpty;

  /// Returns true if the queue contains at least one element.
  bool get isNotEmpty => _queue.isNotEmpty;

  /// The total number of elements currently in the queue.
  int get length => _queue.length;

  /// Adds a [fiber] to the queue in topologically sorted position.
  void add(Fiber fiber) {
    int lo = 0, hi = _queue.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      final cmp = _queue[mid].compareTo(fiber);
      if (cmp < 0) {
        lo = mid + 1;
      } else if (cmp > 0) {
        hi = mid;
      } else {
        if (identical(_queue[mid], fiber)) {
          return;
        }
        if (_queue[mid].id < fiber.id) {
          lo = mid + 1;
        } else {
          hi = mid;
        }
      }
    }
    _queue.insert(lo, fiber);
  }

  /// Removes and returns the topologically next fiber in the queue.
  ///
  /// Throws a [StateError] if the queue is empty.
  Fiber removeFirst() {
    if (_queue.isEmpty) throw StateError("No elements in queue");
    return _queue.removeAt(0);
  }

  /// Clears all elements from the queue.
  void clear() {
    _queue.clear();
  }

  /// Returns a copy of all fibers in the queue.
  List<Fiber> get toList => List<Fiber>.from(_queue);
}
