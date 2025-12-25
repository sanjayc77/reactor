import 'package:reactor/reactor.dart';
import 'package:test/test.dart';

// Mock Host Component (Leaf in the recursion sense)
class Group extends Component {
  final List<Component> children;
  const Group({this.children = const []});

  @override
  Component render() => const Component.empty();
}

class OneChild extends Component {
  final int id;
  final Component child;

  const OneChild({
    required this.id,
    required this.child,
  });

  @override
  Component render() => child;
}

class MultipleChildren extends Component {
  final int id;
  final String name;
  final List<Component> children;

  const MultipleChildren({
    required this.id,
    required this.name,
    required this.children,
  });

  @override
  Component render() => Group(children: children);
}

class Leaf extends Component {
  const Leaf();

  @override
  Component render() => const Component.empty();
}

void main() {
  group('Component Render Logic', () {
    test('Leaf returns Component.empty()', () {
      final result = const Leaf().render();
      expect(result, equals(const Component.empty()));
    });

    test('OneChild returns its child Component', () {
      const child = Leaf();
      final result = const OneChild(id: 1, child: child).render();
      expect(result, equals(child));
    });

    test('MultipleChildren returns a Group with child Components', () {
      const leaf = Leaf();
      const one = OneChild(id: 2, child: leaf);

      final result = const MultipleChildren(
        id: 1,
        name: 'test',
        children: [
          leaf,
          one,
          leaf,
        ],
      ).render();

      expect(result, isA<Group>());
      final group = result as Group;
      expect(group.children, hasLength(3));

      expect(group.children.first, isA<Leaf>());
      expect(group.children[1], isA<OneChild>());
      expect(group.children.last, isA<Leaf>());
    });

    test('Components const equality works', () {
      const leaf1 = Leaf();
      const leaf2 = Leaf();
      expect(leaf1, equals(leaf2));
      expect(identical(leaf1, leaf2), isTrue);

      // Note: List equality in Dart const constructors requires the list instance to be const/identical
      // or standard equality check.
      // Since we pass const list literals? No, we passed variable.
      // Let's use const list literal to be safe for canonicalization check.

      const c1 = Group(children: [Leaf()]);
      const c2 = Group(children: [Leaf()]);

      expect(c1, equals(c2));
      expect(identical(c1, c2), isTrue);
    });
  });
}
