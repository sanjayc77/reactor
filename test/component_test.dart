import 'package:reactor/reactor.dart';
import 'package:test/test.dart';

class MultipleChildren extends Component {
  const MultipleChildren();

  @override
  RenderResult render() {
    return [
      Leaf(),
      Leaf(),
      Leaf(),
    ];
  }
}

class Leaf extends Component {
  const Leaf();

  @override
  RenderResult render() {
    return null;
  }
}

class OneChild extends Component {
  const OneChild();

  @override
  RenderResult render() {
    return Leaf();
  }
}

void main() {
  group('Component Render Logic', () {
    test('Leaf returns null', () {
      expect(const Leaf().render(), null);
    });

    test('OneChild returns a Component', () {
      final result = const OneChild().render();
      expect(result, isA<Leaf>());
      expect(result, isA<Component>());
    });

    test('MultipleChildren returns a List of Components', () {
      final result = const MultipleChildren().render();
      expect(result, isA<List>());
      final list = result as List;
      expect(list.length, 3);
      expect(list[0], isA<Component>());
    });
  });
}
