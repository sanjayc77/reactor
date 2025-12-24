import 'package:reactor/reactor.dart';
import 'package:test/test.dart';

class OneChild implements Component {
  final int id;
  final Component child;

  const OneChild({
    required this.id,
    required this.child,
  });

  @override
  Element render() => Element({#id: id}, [child], 'OneChild');
}

class MultipleChildren implements Component {
  final int id;
  final String name;
  final List<Component> children;

  const MultipleChildren({
    required this.id,
    required this.name,
    required this.children,
  });

  @override
  Element render() => Element(
        {#id: id, #name: name},
        children,
        'MultipleChildren',
      );
}

class Leaf implements Component {
  const Leaf();

  @override
  Element render() => const Element.empty('Leaf');
}

void main() {
  group('Component Render Logic', () {
    test('Leaf has no children', () {
      final result = const Leaf().render();
      expect(result, isA<Element>());
      expect(result.children, isEmpty);
    });

    test('OneChild returns an Element with one child Component', () {
      final result = OneChild(id: 1, child: Leaf()).render();
      expect(result, isA<Element>());
      expect(result.children, hasLength(1));
      expect(result.children.first, isA<Component>());
      expect(result.children.first, isA<Leaf>());
    });

    test('MultipleChildren returns an Element with child Components', () {
      final result = const MultipleChildren(
        id: 1,
        name: 'test',
        children: [
          Leaf(),
          OneChild(id: 2, child: Leaf()),
          Leaf(),
        ],
      ).render();
      expect(result, isA<Element>());
      expect(result.children, hasLength(3));
      // Verify children are Components (lazy), not Elements (eagerly rendered)
      expect(result.children.first, isA<Leaf>());
      expect(result.children[1], isA<OneChild>());
      expect(result.children.last, isA<Leaf>());
    });

    test('Components can be const constructed', () {
      const leaf = Leaf();
      const one = OneChild(id: 1, child: leaf);
      const multiple = MultipleChildren(
        id: 1,
        name: 'const test',
        children: [leaf, one],
      );

      final result = multiple.render();
      expect(result.props, equals({#id: 1, #name: 'const test'}));
      expect(result.children, hasLength(2));
      expect(result.children[0], isA<Leaf>());
      expect(result.children[1], isA<OneChild>());
    });
  });
}
