import 'dart:ui';
import 'package:test/test.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_ui/src/widgets/render.dart';

class StaticBox extends StatelessWidget {
  final Size size;
  const StaticBox(this.size, {super.key});

  @override
  Component? build() {
    return Render(
      constraints: BoxConstraints.tight(size),
      measure: (children) => Layout(size: size),
    );
  }
}

void main() {
  test('Stack positions children correctly', () {
    Layout? result;

    final root = ContextProvider(
      context: constraintsContext,
      value: const BoxConstraints(maxWidth: 200, maxHeight: 200),
      child: Gather<Layout>(
        children: const [
          Stack(
            children: [
              StaticBox(Size(100, 100)),
              Positioned(
                right: 10,
                bottom: 10,
                child: StaticBox(Size(50, 50)),
              ),
              Positioned(
                left: 20,
                top: 20,
                child: StaticBox(Size(30, 30)),
              ),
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
    expect(result!.size, const Size(100, 100));

    final children = result!.children!;
    expect(children.length, 3);

    // Child 0: 100x100 at (0,0) (Alignment.topLeft default)
    expect(children[0].size, const Size(100, 100));
    expect(children[0].offset, Offset.zero);

    // Child 1: 50x50 at (100 - 50 - 10, 100 - 50 - 10) = (40, 40)
    expect(children[1].size, const Size(50, 50));
    expect(children[1].offset, const Offset(40, 40));

    // Child 2: 30x30 at (20, 20)
    expect(children[2].size, const Size(30, 30));
    expect(children[2].offset, const Offset(20, 20));
  });

  test('Stack uses alignment for non-positioned children', () {
    Layout? result;

    final root = ContextProvider(
      context: constraintsContext,
      value: const BoxConstraints(maxWidth: 200, maxHeight: 200),
      child: Gather<Layout>(
        children: const [
          Stack(
            alignment: Alignment.center,
            children: [
              StaticBox(Size(100, 100)),
              StaticBox(Size(50, 50)),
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
    expect(result!.size, const Size(100, 100));

    final children = result!.children!;
    expect(children[0].offset, Offset.zero); // 100x100 in 100x100 centered
    expect(
        children[1].offset, const Offset(25, 25)); // 50x50 in 100x100 centered
  });
}
