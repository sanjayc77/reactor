import 'package:test/test.dart';
import 'package:reactor_core/reactor_core.dart';

class Wrapper extends Component {
  final Iterable<Component> children;
  const Wrapper({required this.children});
  @override
  Iterable<Component>? render() => children;
}

class Counter extends Component {
  final String id;
  const Counter(this.id);

  static Map<String, int> renderCounts = {};

  @override
  Iterable<Component>? render() {
    renderCounts[id] = (renderCounts[id] ?? 0) + 1;
    return null;
  }
}

void main() {
  group('Reassemble', () {
    setUp(() {
      Counter.renderCounts.clear();
    });

    test('marks all fibers as dirty recursively and re-renders', () {
      final r = reconcile(
        const Wrapper(
          children: [
            Counter('a'),
            Counter('b'),
          ],
        ),
      );

      r.reconcile();
      expect(Counter.renderCounts['a'], 1);
      expect(Counter.renderCounts['b'], 1);

      // Reassemble should force re-render
      r.reassemble();
      r.reconcile();
      expect(Counter.renderCounts['a'], 2);
      expect(Counter.renderCounts['b'], 2);
    });

    test('re-renders even if components are identical (const)', () {
      _ConstantComponent.renderCount = 0;

      const root = _ConstantComponent();
      final r = reconcile(root);

      r.reconcile();
      expect(_ConstantComponent.renderCount, 1);

      // Normal reconcile should bail out if nothing changed
      r.reconcile();
      expect(_ConstantComponent.renderCount, 1);

      // Reassemble should force re-render
      r.reassemble();
      r.reconcile();
      expect(_ConstantComponent.renderCount, 2);
    });

    test('works with Gather continuations (Resume)', () {
      int resumeCount = 0;

      final r = reconcile(Gather<int>(
          children: const [Yeet(value: 1)],
          then: (values) {
            resumeCount++;
            return null;
          }));

      r.reconcile();
      expect(resumeCount, 1);

      r.reassemble();
      r.reconcile();
      expect(resumeCount, 2);
    });
  });
}

class _ConstantComponent extends Component {
  const _ConstantComponent();
  static int renderCount = 0;
  @override
  Iterable<Component>? render() {
    renderCount++;
    return null;
  }
}
