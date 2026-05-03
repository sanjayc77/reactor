import 'dart:ui';
import 'package:reactor_core/reactor_core.dart';
import '../rendering.dart';
import '../widgets.dart';

class Box extends StatelessWidget with Measureable, Drawable {
  final Color color;
  final Size? size;
  final Component? child;

  const Box({super.key, required this.color, this.size, this.child});

  @override
  BoxConstraints getChildConstraints(BoxConstraints constraints) {
    final finalSize = constraints.constrain(size ?? Size.infinite);
    return BoxConstraints.tight(finalSize);
  }

  @override
  Layout measure(BuildContext context, List<Layout> children) {
    final finalSize = context.constraints.constrain(size ?? Size.infinite);
    return Layout(
      size: finalSize,
      drawable: this,
      children: children.isNotEmpty
          ? [children.first.copyWith(offset: Offset.zero)]
          : null,
    );
  }

  @override
  void draw(Canvas canvas, Offset offset, Layout result) {
    canvas.drawRect(offset & result.size, Paint()..color = color);
  }

  @override
  Component? build(BuildContext context) => child;
}

class Padding extends StatelessWidget with Measureable {
  final EdgeInsets padding;
  final Component child;

  const Padding({super.key, required this.padding, required this.child});

  @override
  BoxConstraints getChildConstraints(BoxConstraints constraints) {
    return constraints.deflate(padding);
  }

  @override
  Layout measure(BuildContext context, List<Layout> children) {
    if (children.isEmpty) {
      return Layout(size: padding.collapsedSize);
    }
    final childResult = children.first;
    final size = Size(
      childResult.size.width + padding.left + padding.right,
      childResult.size.height + padding.top + padding.bottom,
    );
    return Layout(
      size: size,
      children: [
        childResult.copyWith(offset: Offset(padding.left, padding.top))
      ],
    );
  }

  @override
  Component? build(BuildContext context) => child;
}

class Text extends StatelessWidget with Measureable, Drawable {
  final String text;
  final Color color;
  final double fontSize;

  const Text(this.text,
      {super.key, this.color = const Color(0xFF000000), this.fontSize = 14.0});

  @override
  Layout measure(BuildContext context, List<Layout> children) {
    final pb = ParagraphBuilder(ParagraphStyle(
      fontSize: fontSize,
    ))
      ..pushStyle(TextStyle(color: color))
      ..addText(text);

    final paragraph = pb.build()
      ..layout(ParagraphConstraints(width: context.constraints.maxWidth));

    final size = Size(paragraph.longestLine, paragraph.height);

    return Layout(
      size: size,
      drawable: this,
      data: paragraph,
    );
  }

  @override
  void draw(Canvas canvas, Offset offset, Layout layout) {
    final paragraph = layout.data as Paragraph;
    canvas.drawParagraph(paragraph, offset);
  }

  @override
  Component? build(BuildContext context) => null;
}

class Flexible extends StatelessWidget with Measureable {
  final int flex;
  final Component child;
  const Flexible({super.key, this.flex = 1, required this.child});

  @override
  Layout measure(BuildContext context, List<Layout> children) {
    if (children.isEmpty) {
      return const Layout(size: Size.zero);
    }
    final res = children.first;
    return Layout(
      size: res.size,
      drawable: res.drawable,
      children: res.children,
      flex: flex,
      data: res.data,
    );
  }

  @override
  Component? build(BuildContext context) => child;
}

class Expanded extends Flexible {
  const Expanded({super.key, super.flex = 1, required super.child});
}

class Flex extends StatelessWidget with Measureable {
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
  Layout measure(BuildContext context, List<Layout> children) {
    if (children.isEmpty) {
      return const Layout(size: Size.zero);
    }

    double totalFlex = 0;
    double usedMainSpace = 0;
    double maxCrossSize = 0;

    for (final res in children) {
      if (res.flex > 0) {
        totalFlex += res.flex;
      } else {
        usedMainSpace +=
            direction == Axis.horizontal ? res.size.width : res.size.height;
      }
      final crossSize =
          direction == Axis.horizontal ? res.size.height : res.size.width;
      if (crossSize > maxCrossSize) maxCrossSize = crossSize;
    }

    final mainMax =
        direction == Axis.horizontal ? context.constraints.maxWidth : context.constraints.maxHeight;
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
          if (children.length > 1) {
            spacing = remainingSpace / (children.length - 1);
          }
          break;
        case MainAxisAlignment.spaceAround:
          spacing = remainingSpace / children.length;
          currentPos = spacing / 2;
          break;
        case MainAxisAlignment.spaceEvenly:
          spacing = remainingSpace / (children.length + 1);
          currentPos = spacing;
          break;
      }
    }

    final List<Layout> positionedChildren = [];

    for (final res in children) {
      double mainSize =
          direction == Axis.horizontal ? res.size.width : res.size.height;
      double crossSize =
          direction == Axis.horizontal ? res.size.height : res.size.width;

      if (res.flex > 0) {
        mainSize = (res.flex / totalFlex) * remainingSpace;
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
      size: context.constraints.constrain(finalSize),
      children: positionedChildren,
    );
  }

  @override
  Component? build(BuildContext context) => Fragment(children);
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
