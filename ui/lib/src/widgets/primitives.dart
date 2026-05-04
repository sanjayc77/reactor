import 'dart:ui';
import 'package:reactor_core/reactor_core.dart';
import '../rendering.dart';
import 'widget.dart';

class Box extends StatelessWidget {
  final Color color;
  final Size? size;
  final Component? child;

  const Box({super.key, required this.color, this.size, this.child});

  @override
  Component? build() {
    final constraints = useContext(constraintsContext);
    final paint = useMemo(() => Paint()..color = color, [color]);

    final finalSize = constraints.constrain(size ?? Size.infinite);

    return Render(
      child: child,
      constraints: BoxConstraints.tight(finalSize),
      measure: (children) => Layout(
        size: finalSize,
        children: children.isNotEmpty
            ? [children.first.copyWith(offset: Offset.zero)]
            : null,
      ),
      draw: (canvas, offset, layout) {
        canvas.drawRect(offset & layout.size, paint);
      },
    );
  }
}

class Padding extends StatelessWidget {
  final EdgeInsets padding;
  final Component child;

  const Padding({super.key, required this.padding, required this.child});

  @override
  Component? build() {
    // Get parent constraints.
    final constraints = useContext(constraintsContext);
    // Inflate parent constraints by the padding amount to get the child's constraints.
    final innerConstraints = constraints.deflate(padding);

    return Render(
      child: child,
      constraints: innerConstraints,
      measure: (childLayouts) {
        if (childLayouts.isEmpty) {
          return Layout(size: padding.collapsedSize);
        }
        final childLayout = childLayouts.first;
        final size = Size(
          childLayout.size.width + padding.left + padding.right,
          childLayout.size.height + padding.top + padding.bottom,
        );
        return Layout(
          size: size,
          children: [
            childLayout.copyWith(offset: Offset(padding.left, padding.top))
          ],
        );
      },
    );
  }
}

class Text extends StatelessWidget {
  final String text;
  final Color color;
  final double fontSize;

  const Text(this.text,
      {super.key, this.color = const Color(0xFF000000), this.fontSize = 14.0});

  @override
  Component? build() {
    final constraints = useContext(constraintsContext);

    final paragraph = useMemo(() {
      final pb = ParagraphBuilder(ParagraphStyle(fontSize: fontSize))
        ..pushStyle(TextStyle(color: color))
        ..addText(text);

      return pb.build()
        ..layout(ParagraphConstraints(width: constraints.maxWidth));
    }, [text, color, fontSize, constraints.maxWidth]);

    return Render(
      measure: (children) => Layout(
        size: Size(paragraph.longestLine, paragraph.height),
      ),
      draw: (canvas, offset, layout) {
        canvas.drawParagraph(paragraph, offset);
      },
    );
  }
}

class Flexible extends StatelessWidget {
  final int flex;
  final FlexFit fit;
  final Component child;
  const Flexible(
      {super.key, this.flex = 1, this.fit = FlexFit.loose, required this.child});

  @override
  Component? build() {
    return Render(
      child: child,
      measure: (children) {
        if (children.isEmpty) {
          return const Layout(size: Size.zero);
        }
        final res = children.first;
        return res.copyWith(data: FlexLayoutData(flex: flex, fit: fit));
      },
    );
  }
}

class Expanded extends Flexible {
  const Expanded({super.key, super.flex = 1, required super.child})
      : super(fit: FlexFit.tight);
}

class Flex extends StatelessWidget {
  final Axis direction;
  final List<Component> children;
  final MainAxisAlignment mainAxisAlignment;
  final CrossAxisAlignment crossAxisAlignment;

  const Flex({
    super.key,
    required this.direction,
    required this.children,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.crossAxisAlignment = CrossAxisAlignment.center,
  });

  @override
  Component? build() {
    final constraints = useContext(constraintsContext);

    return Render(
      child: Fragment(children),
      measure: (results) {
        if (results.isEmpty) {
          return const Layout(size: Size.zero);
        }

        double totalFlex = 0;
        double usedMainSpace = 0;
        double maxCrossSize = 0;

        for (final res in results) {
          final data = res.data;
          if (data is FlexLayoutData && data.flex > 0) {
            totalFlex += data.flex;
          } else {
            usedMainSpace +=
                direction == Axis.horizontal ? res.size.width : res.size.height;
          }
          final crossSize =
              direction == Axis.horizontal ? res.size.height : res.size.width;
          if (crossSize > maxCrossSize) maxCrossSize = crossSize;
        }

        final mainMax = direction == Axis.horizontal
            ? constraints.maxWidth
            : constraints.maxHeight;
        final remainingSpace =
            (mainMax - usedMainSpace).clamp(0.0, double.infinity);

        double currentPos = 0;
        double spacing = 0;

        if (totalFlex == 0) {
          switch (mainAxisAlignment) {
            case MainAxisAlignment.start:
              currentPos = 0;
              break;
            case MainAxisAlignment.end:
              currentPos = remainingSpace;
              break;
            case MainAxisAlignment.center:
              currentPos = remainingSpace / 2;
              break;
            case MainAxisAlignment.spaceBetween:
              if (results.length > 1) {
                spacing = remainingSpace / (results.length - 1);
              }
              break;
            case MainAxisAlignment.spaceAround:
              spacing = remainingSpace / results.length;
              currentPos = spacing / 2;
              break;
            case MainAxisAlignment.spaceEvenly:
              spacing = remainingSpace / (results.length + 1);
              currentPos = spacing;
              break;
          }
        }

        final List<Layout> positionedChildren = [];

        for (final res in results) {
          double mainSize =
              direction == Axis.horizontal ? res.size.width : res.size.height;
          double crossSize =
              direction == Axis.horizontal ? res.size.height : res.size.width;

          final data = res.data;
          if (data is FlexLayoutData && data.flex > 0) {
            final flexShare = (data.flex / totalFlex) * remainingSpace;
            if (data.fit == FlexFit.tight) {
              mainSize = flexShare;
            } else {
              // Loose: take up to flexShare
              mainSize = mainSize.clamp(0.0, flexShare);
            }
          }

          double crossOffset = 0;
          if (crossAxisAlignment == CrossAxisAlignment.stretch) {
            crossSize = maxCrossSize;
          } else {
            switch (crossAxisAlignment) {
              case CrossAxisAlignment.start:
                crossOffset = 0;
                break;
              case CrossAxisAlignment.end:
                crossOffset = maxCrossSize - crossSize;
                break;
              case CrossAxisAlignment.center:
                crossOffset = (maxCrossSize - crossSize) / 2;
                break;
              default:
                break;
            }
          }

          positionedChildren.add(res.copyWith(
            offset: direction == Axis.horizontal
                ? Offset(currentPos, crossOffset)
                : Offset(crossOffset, currentPos),
            size: direction == Axis.horizontal
                ? Size(mainSize, crossSize)
                : Size(crossSize, mainSize),
          ));

          currentPos += mainSize + spacing;
        }

        final finalSize = direction == Axis.horizontal
            ? Size(currentPos, maxCrossSize)
            : Size(maxCrossSize, currentPos);

        return Layout(
          size: constraints.constrain(finalSize),
          children: positionedChildren,
        );
      },
    );
  }
}

class Fragment extends Component {
  final List<Component> children;
  const Fragment(this.children);
  @override
  Iterable<Component> render() => children;
}

class Row extends Flex {
  const Row({
    super.key,
    super.mainAxisAlignment,
    super.crossAxisAlignment,
    required super.children,
  }) : super(direction: Axis.horizontal);
}

class Column extends Flex {
  const Column({
    super.key,
    super.mainAxisAlignment,
    super.crossAxisAlignment,
    required super.children,
  }) : super(direction: Axis.vertical);
}
