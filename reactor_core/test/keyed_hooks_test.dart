import 'package:reactor_core/reactor_core.dart';
import 'package:test/test.dart';

final List<String> logs = [];

class Leaf extends Component {
  final dynamic value;
  const Leaf(this.value);
  @override
  render() => null;
}

class KeyedStability extends Component {
  final void Function(void Function(bool)) onMount;
  const KeyedStability(this.onMount);

  @override
  render() {
    final (isAdvanced, setIsAdvanced) = useState(false);
    useEffect(() {
      onMount(setIsAdvanced);
      return null;
    }, []);

    if (isAdvanced) {
      // Keyed Hook: Should NOT shift Hook[1]
      useState('advanced', id: 'adv');
    }

    final (name, _) = useState('Guest');
    logs.add('Render: name=$name');

    return Leaf(name);
  }
}

class KeyedLoop extends Component {
  final List<String> items;
  const KeyedLoop(this.items);

  @override
  render() {
    for (final item in items) {
      // Each item has its own stable state slot
      final (val, _) = useState(item, id: 'item_$item');
      logs.add('Item: $val');
    }
    return const Leaf('loop');
  }
}

class Collision extends Component {
  const Collision();
  @override
  render() {
    useState(1, id: 'shared');
    useState(2, id: 'shared');
    return null;
  }
}

class IndexConflict extends Component {
  const IndexConflict();
  @override
  render() {
    useState(1, id: 0); // Claims identity 0
    useState(2); // Tries to claim identity 0 (positional index 0)
    return null;
  }
}

void main() {
  setUp(() {
    logs.clear();
  });

  test('keyed hooks prevent positional shift in conditionals', () {
    late void Function(bool) setIsAdvanced;
    render(KeyedStability((setter) => setIsAdvanced = setter));

    expect(logs, ['Render: name=Guest']);
    logs.clear();

    // Enable advanced mode (inserts a hook at ID 'adv')
    setIsAdvanced(true);

    // In a positional-only system, Hook[1] ('Guest') would have been stolen by
    // the conditional hook. But because Hook['adv'] doesn't increment the index,
    // Hook[1] remains 'Guest'.
    expect(logs, ['Render: name=Guest']);
  });

  test('keyed hooks provide stable state in loops', () {
    // Initial Render
    render(const KeyedLoop(['A', 'B']));
    expect(logs, ['Item: A', 'Item: B']);

    logs.clear();

    // Reorder and add items
    // If hooks were positional, index 0 would get 'C', index 1 would get 'A'...
    // With keys, 'A' and 'B' should keep their previous state if we had setters,
    // but here we demonstrate they don't collide.
    render(const KeyedLoop(['C', 'A', 'B']));
    expect(logs, ['Item: C', 'Item: A', 'Item: B']);
  });

  test('explicit ID collision throws error', () {
    expect(() => render(const Collision()), throwsStateError);
  });

  test('ID conflict with positional index throws error', () {
    expect(() => render(const IndexConflict()), throwsStateError);
  });
}
