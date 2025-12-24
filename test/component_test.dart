import 'package:reactor/reactor.dart';
import 'package:test/test.dart';

class OneChild extends Component {
  const OneChild([
    Map<Symbol, Object>? props,
    List<Component> children = const [],
  ]) : super(props, children);

  int get id => props![#id] as int;
  Component get child => children.single;
}

class MultipleChildren extends Component {
  const MultipleChildren([
    Map<Symbol, Object>? props,
    List<Component> children = const [],
  ]) : super(props, children);

  int get id => props![#id] as int;
  String get name => props![#name] as String;
}

class Leaf extends Component {
  const Leaf();
}

void main() {
  group('Component Render Logic', () {
    test('Leaf returns null', () {
      expect(const Leaf().render(), []);
    });

    test('OneChild returns a Component', () {
      final result = const OneChild({#id: 1}, [Leaf()]).render();
      expect(result, isA<List<Component>>());
      expect(result, hasLength(1));
      expect(result[0], isA<Component>());
    });

    test('MultipleChildren returns a List of Components', () {
      final result = const MultipleChildren(
        {#id: 1, #name: 'test'},
        [
          Leaf(),
          OneChild({#id: 2}, [Leaf()]),
          Leaf(),
        ],
      ).render();
      expect(result, isA<List>());
      final list = result as List;
      expect(list.length, 3);
      expect(list[0], isA<Component>());
    });

    test('Components can be const constructed', () {
      const leaf = Leaf();
      const one = OneChild({#id: 1}, [leaf]);
      const multiple =
          MultipleChildren({#id: 1, #name: 'const test'}, [leaf, one]);

      expect(one.props, equals({#id: 1}));
      // Note: OneChild implementation logic might generally expect .single,
      // but here we just check if data flows through.
      expect(one.children, equals([leaf]));
      expect(multiple.children, equals([leaf, one]));
    });
  });
}
