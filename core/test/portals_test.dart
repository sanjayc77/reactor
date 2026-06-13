import 'package:reactor_core/reactor_core.dart';
import 'package:test/test.dart';

final List<String> logs = [];

class Leaf extends Component {
  final dynamic value;
  const Leaf(this.value);

  @override
  get props => (value,);

  @override
  render() {
    logs.add('Leaf: $value');
    return null;
  }
}

const testPortal = Portal('testPortal');

// We do NOT override props here so that we can force it to
// re-render and trigger updates.
class PortalTestApp extends Component {
  final bool showQuote;
  final String quoteContent;
  final Component mainChild;

  const PortalTestApp({
    required this.showQuote,
    required this.quoteContent,
    required this.mainChild,
  });

  @override
  Iterable<Component>? render() {
    return [
      Unquote(
        portal: testPortal,
        children: [
          mainChild,
          if (showQuote)
            Quote(portal: testPortal, children: [Leaf(quoteContent)]),
        ],
      ),
    ];
  }
}

void main() {
  setUp(() {
    logs.clear();
  });

  group('Quote/Unquote Portals', () {
    test('routes quoted children to the portal exit tree', () {
      final reconciler = reconcile(
        const PortalTestApp(
          showQuote: true,
          quoteContent: 'hello portal',
          mainChild: Leaf('main content'),
        ),
      );

      expect(logs, ['Leaf: main content', 'Leaf: hello portal']);
      logs.clear();

      // Update quote content
      reconciler.update(
        const PortalTestApp(
          showQuote: true,
          quoteContent: 'hello portal updated',
          mainChild: Leaf('main content'),
        ),
      );
      reconciler.reconcile();

      // Since mainChild is const and its props haven't changed, it bails out.
      // Quote is also not const, so it runs and updates the portal registry.
      // The portal root is marked dirty and re-renders, rendering
      // the new Leaf content.
      expect(logs, ['Leaf: hello portal updated']);
    });

    test('quoted subtrees are cleaned up when Quote is unmounted', () {
      final reconciler = reconcile(
        const PortalTestApp(
          showQuote: true,
          quoteContent: 'visible content',
          mainChild: Leaf('main content'),
        ),
      );

      expect(logs, ['Leaf: main content', 'Leaf: visible content']);
      logs.clear();

      // Unmount the quote
      reconciler.update(
        const PortalTestApp(
          showQuote: false,
          quoteContent: 'hidden content',
          mainChild: Leaf('main content'),
        ),
      );
      reconciler.reconcile();

      // Since mainChild is const and unchanged, it bails out.
      // Quote is unmounted, so it clears the registry and dirty-marks the
      // portal root. portalRoot renders again, with 0 children, producing
      // no logs.
      expect(logs, isEmpty);
    });
  });
}
