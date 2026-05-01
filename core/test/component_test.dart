import 'package:reactor_core/reactor_core.dart';
import 'package:test/test.dart';

class OneChild extends Component {
  final int id;
  final Component child;

  const OneChild({
    required this.id,
    required this.child,
  });

  @override
  Iterable<Component>? render() => child;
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
  Iterable<Component>? render() => children;
}

class Leaf extends Component {
  const Leaf();

  @override
  Iterable<Component>? render() => null;
}

void main() {
  group('Component Render Logic', () {
    test('Leaf returns null', () {
      final result = const Leaf().render();
      expect(result, isNull);
    });

    test('OneChild returns its child Component', () {
      const child = Leaf();
      final result = const OneChild(id: 1, child: child).render();
      expect(result, equals(child));
    });

    test('MultipleChildren returns a list of child Components', () {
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

      expect(result, isA<List<Component>>());
      final list = result as List<Component>;
      expect(list, hasLength(3));

      expect(list.first, isA<Leaf>());
      expect(list[1], isA<OneChild>());
      expect(list.last, isA<Leaf>());
    });

    test('Components const equality works', () {
      const leaf1 = Leaf();
      const leaf2 = Leaf();
      expect(leaf1, equals(leaf2));
      expect(identical(leaf1, leaf2), isTrue);

      // Verify that const instances with identical structure (including children lists)
      // are canonicalized to the same instance.

      const c1 = MultipleChildren(
        id: 1,
        name: 'test',
        children: [Leaf()],
      );
      const c2 = MultipleChildren(
        id: 1,
        name: 'test',
        children: [Leaf()],
      );

      expect(c1, equals(c2));
      expect(identical(c1, c2), isTrue);
    });
  });
}
