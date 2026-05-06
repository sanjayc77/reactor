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
