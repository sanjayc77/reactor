import 'dart:ui';
import 'package:test/test.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_ui/src/widgets/render.dart';

class StaticBox extends StatelessWidget {
  final Size size;
  final Component? child;
  const StaticBox(this.size, {super.key, this.child});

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
  test('Stack layouts children correctly', () {
    Layout? result;

    final root = ContextProvider(
      context: constraintsContext,
      value: const BoxConstraints(maxWidth: 100, maxHeight: 100),
      child: Gather<Layout>(
        children: const [
          Stack(
            children: [
              StaticBox(Size(50, 50)),
              Positioned(
                right: 10,
                bottom: 10,
                child: StaticBox(Size(20, 20)),
              ),
            ],
          ),
        ],
        then: (results) {
          if (results.isNotEmpty) result = results.last;
          return null;
        },
      ),
    );

    reconcile(root).reconcile();

    expect(result, isNotNull);
    // Max of (50, 20) is 50.
    expect(result!.size, const Size(50, 50));

    final children = result!.children!;
    expect(children.length, 2);

    // Child 0: 50x50 at (0,0)
    expect(children[0].offset, Offset.zero);

    // Child 1: Positioned right 10, bottom 10.
    // Stack size is 50x50. Child size 20x20.
    // x = 50 - 20 - 10 = 20.
    // y = 50 - 20 - 10 = 20.
    expect(children[1].offset, const Offset(20, 20));
  });

  test('Align positions child correctly', () {
    Layout? result;

    final root = ContextProvider(
      context: constraintsContext,
      value: const BoxConstraints(maxWidth: 100, maxHeight: 100),
      child: Gather<Layout>(
        children: const [
          Align(
            alignment: Alignment.bottomRight,
            child: StaticBox(Size(20, 20)),
          ),
        ],
        then: (results) {
          if (results.isNotEmpty) result = results.last;
          return null;
        },
      ),
    );

    reconcile(root).reconcile();

    expect(result, isNotNull);
    expect(result!.size, const Size(100, 100));

    final child = result!.children!.first;
    expect(child.offset, const Offset(80, 80));
  });

  test('Transform applies matrix correctly', () {
    Layout? result;

    final root = Gather<Layout>(
      children: [
        Transform.rotate(
          angle: 1.0,
          child: const StaticBox(Size(50, 50)),
        ),
      ],
      then: (results) {
        if (results.isNotEmpty) result = results.last;
        return null;
      },
    );

    reconcile(root).reconcile();

    expect(result, isNotNull);
    expect(result!.transform, isNotNull);
    // Check if it's a rotation matrix (simplified check)
    expect(result!.transform!.storage[0], closeTo(0.54, 0.01)); // cos(1.0)
  });

  test('Opacity applies alpha correctly', () {
    Layout? result;

    final root = Gather<Layout>(
      children: const [
        Opacity(
          opacity: 0.5,
          child: StaticBox(Size(50, 50)),
        ),
      ],
      then: (results) {
        if (results.isNotEmpty) result = results.last;
        return null;
      },
    );

    reconcile(root).reconcile();

    expect(result, isNotNull);
    expect(result!.opacity, 0.5);
  });
}
