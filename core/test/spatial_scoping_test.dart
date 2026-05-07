import 'package:test/test.dart';
import 'package:reactor_core/reactor_core.dart';

class Leaf extends Component {
  final String value;
  const Leaf(this.value);

  @override
  Iterable<Component>? render() {
    return [Yeet(value: value)];
  }
}

class InnerBoundary extends Component {
  final Component child;
  const InnerBoundary({required this.child});

  @override
  Iterable<Component>? render() {
    // This gather should stop all yeets from its children
    return [
      Gather<String>(
        reducer: (self, children) => [
          ...children.expand((c) => c as Iterable<String>),
          if (self != null) self as String,
        ],
        children: [child],
        then: (result) {
          // It DOES NOT yeet anything further up
          return null;
        },
      )
    ];
  }
}

void main() {
  test('Spatial reduction should not leak through Gather boundaries', () {
    String? outerResult;

    final reconciler = reconcile(
      Gather<String>(
        reducer: (self, children) => [
          ...children.expand((c) => c as Iterable<String>),
          if (self != null) self as String,
        ],
        children: [
          const InnerBoundary(
            child: Leaf('Hello'),
          ),
        ],
        then: (results) {
          if (results.isNotEmpty) {
            outerResult = results.first;
          }
          return null;
        },
      ),
    );

    reconciler.reconcile();

    // If it leaks, outerResult will be 'Hello' (from the Leaf)
    // If it works, outerResult will be null (because InnerBoundary didn't yeet
    // its result up).
    expect(outerResult, isNull,
        reason: 'Outer gather should not see through the InnerBoundary');
  });

  test('Spatial reduction should bubble if explicitly yeeted', () {
    String? outerResult;

    final reconciler = reconcile(
      Gather<String>(
        reducer: (self, children) => [
          ...children.expand((c) => c as Iterable<String>),
          if (self != null) self as String,
        ],
        children: [
          Gather<String>(
            reducer: (self, children) => [
              ...children.expand((c) => c as Iterable<String>),
              if (self != null) self as String,
            ],
            children: [const Leaf('Bubble')],
            then: (results) {
              // EXPLICIT BUBBLE
              if (results.isEmpty) return null;
              return [Yeet(value: results.first)];
            },
          ),
        ],
        then: (results) {
          if (results.isNotEmpty) {
            outerResult = results.first;
          }
          return null;
        },
      ),
    );

    reconciler.reconcile();

    expect(outerResult, equals('Bubble'),
        reason: 'Outer gather should see explicitly bubbled result');
  });
}
