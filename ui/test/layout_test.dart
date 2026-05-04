import 'dart:ui';
import 'package:test/test.dart';
import 'package:reactor_ui/reactor_ui.dart';

void mockDraw(Canvas canvas, Offset offset, Layout layout) {}

class StaticBox extends StatelessWidget {
  final Size size;
  final Component? child;
  StaticBox(this.size, {this.child});

  @override
  Component? build() {
    final constraints = useContext(constraintsContext);
    final finalSize = constraints.constrain(size);

    return Render(
      child: child,
      constraints: BoxConstraints.tight(finalSize),
      measure: (children) => Layout(
        size: finalSize,
        children: children,
      ),
    );
  }
}

void main() {
  test('Layout handshake works for Padding', () {
    Layout? result;

    final reconciler = reconcile(
      Gather<Layout>(
        children: [
          Padding(
            padding: const EdgeInsets.all(10.0),
            child: StaticBox(const Size(50, 50)),
          ),
        ],
        then: (results) {
          for (final r in results) {
            print('  -> Layout size: ${r.size}');
          }
          if (results.isNotEmpty) {
            result = results.last;
          }
          return null;
        },
      ),
    );

    reconciler.reconcile();

    expect(result, isNotNull);
    expect(result!.size.width, 70);
    expect(result!.size.height, 70);
    expect(result!.draw, isNull);
    expect(result!.children, isNotNull);
    expect(result!.children!.length, 1);
  });

  test('Box correctly constrains and draws child', () {
    Layout? result;

    final reconciler = reconcile(
      Gather<Layout>(
        children: [
          Box(
            color: const Color(0xFFFF0000),
            size: const Size(100, 100),
            child: StaticBox(const Size(50, 50)),
          ),
        ],
        then: (results) {
          if (results.isNotEmpty) {
            result = results.last;
          }
          return null;
        },
      ),
    );

    reconciler.reconcile();

    expect(result, isNotNull);
    expect(result!.size.width, 100);
    expect(result!.size.height, 100);
    expect(result!.draw, isNotNull);

    final childResult = result!.children!.first;
    expect(childResult, isNotNull);
    expect(
        childResult.size, const Size(100, 100)); // tight constraints from Box
  });

  test('Flex correctly layouts children', () {
    Layout? result;

    final root = ContextProvider(
      context: constraintsContext,
      value: const BoxConstraints(maxWidth: 200, maxHeight: 100),
      child: Gather<Layout>(
        children: [
          Row(
            children: [
              StaticBox(const Size(50, 50)),
              Expanded(child: StaticBox(const Size(10, 10))),
            ],
          ),
        ],
        then: (results) {
          if (results.isNotEmpty) {
            result = results.last;
          }
          return null;
        },
      ),
    );

    reconcile(root).reconcile();

    expect(result, isNotNull);
    expect(result!.size.width, 200);
    expect(result!.size.height, 50);
    expect(result!.draw, isNull);

    final children = result!.children!;
    expect(children.length, 2);

    // Child 1: 50x50 at (0,0)
    expect(children[0].size.width, 50);
    expect(children[0].offset, Offset.zero);

    // Child 2: 150x50 at (50,20) -- center aligned on cross axis (height 50)
    expect(children[1].size.width, 150);
    expect(children[1].offset, const Offset(50, 20));
  });
}
