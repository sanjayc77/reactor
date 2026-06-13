import 'dart:ui';

import 'package:reactor_ui/reactor_ui.dart';

class Flexible extends StatelessWidget {
  final int flex;
  final FlexFit fit;
  final Component child;
  const Flexible({
    super.key,
    this.flex = 1,
    this.fit = FlexFit.loose,
    required this.child,
  });

  @override
  get props => (flex, fit, child);

  @override
  Map<String, dynamic> toDebugJSON() => {
    ...super.toDebugJSON(),
    'flex': flex,
    'fit': fit.toString(),
  };

  @override
  Component? build() {
    return Render(
      child: child,
      measure: (children) {
        if (children.isEmpty) {
          return const Layout(size: Size.zero);
        }
        final res = children.first;
        return res.copyWith(
          data: FlexLayoutData(flex: flex, fit: fit),
        );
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
  final double gap;

  const Flex({
    super.key,
    required this.direction,
    required this.children,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    this.gap = 0.0,
  });

  @override
  get props => (
    direction,
    Fragment(children),
    mainAxisAlignment,
    crossAxisAlignment,
    gap,
  );

  @override
  Map<String, dynamic> toDebugJSON() => {
    ...super.toDebugJSON(),
    'direction': direction.toString(),
    'mainAxisAlignment': mainAxisAlignment.toString(),
    'crossAxisAlignment': crossAxisAlignment.toString(),
    'gap': gap,
  };

  @override
  Component? build() {
    final constraints = useContext(constraintsContext);

    final mainMax = direction == Axis.horizontal
        ? constraints.maxWidth
        : constraints.maxHeight;

    final isStretch = crossAxisAlignment == CrossAxisAlignment.stretch;

    // Build constraints for children.
    final childConstraints = direction == Axis.horizontal
        ? BoxConstraints(
            minWidth: 0,
            maxWidth: mainMax,
            minHeight: isStretch ? constraints.minHeight : 0,
            maxHeight: constraints.maxHeight,
          )
        : BoxConstraints(
            minWidth: isStretch ? constraints.minWidth : 0,
            maxWidth: constraints.maxWidth,
            minHeight: 0,
            maxHeight: mainMax,
          );

    return Render(
      child: Fragment(children),
      constraints: childConstraints,
      measure: (results) {
        if (results.isEmpty) {
          return const Layout(size: Size.zero);
        }

        double totalFlex = 0;
        double usedMainSpace = 0;
        double maxCrossSize = 0;

        for (final res in results) {
          final data = res.data;
          final size = direction == Axis.horizontal
              ? res.size.width
              : res.size.height;
          if (data case FlexLayoutData(:final flex) when flex > 0) {
            totalFlex += flex;
          } else {
            usedMainSpace += size;
          }
          final crossSize = direction == Axis.horizontal
              ? res.size.height
              : res.size.width;
          if (crossSize > maxCrossSize) maxCrossSize = crossSize;
        }

        // 2. Main-Axis Space Distribution
        final totalGap = results.length > 1 ? (results.length - 1) * gap : 0.0;
        final remainingSpace = (mainMax - usedMainSpace - totalGap).clamp(
          0.0,
          mainMax,
        );
        final flexShare = totalFlex > 0 ? remainingSpace / totalFlex : 0.0;

        double spacing = 0;
        double currentPos = 0;

        if (totalFlex == 0 && remainingSpace > 0) {
          switch (mainAxisAlignment) {
            case MainAxisAlignment.start:
              break;
            case MainAxisAlignment.end:
              currentPos = remainingSpace;
              break;
            case MainAxisAlignment.center:
              currentPos = remainingSpace / 2;
              break;
            case MainAxisAlignment.spaceBetween:
              spacing = results.length > 1
                  ? remainingSpace / (results.length - 1)
                  : 0;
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

        // 3. Second pass: Position children and final measurement
        final List<Layout> positionedChildren = [];
        for (final res in results) {
          final data = res.data;
          double mainSize = direction == Axis.horizontal
              ? res.size.width
              : res.size.height;
          double crossSize = direction == Axis.horizontal
              ? res.size.height
              : res.size.width;

          if (data case FlexLayoutData(:final flex) when flex > 0) {
            mainSize = flexShare * flex;
          }

          // Cross-axis alignment
          double crossOffset = 0;
          switch (crossAxisAlignment) {
            case CrossAxisAlignment.start:
              break;
            case CrossAxisAlignment.end:
              crossOffset = maxCrossSize - crossSize;
              break;
            case CrossAxisAlignment.center:
              crossOffset = (maxCrossSize - crossSize) / 2;
              break;
            case CrossAxisAlignment.stretch:
              crossSize = maxCrossSize;
              break;
          }

          positionedChildren.add(
            res.copyWith(
              offset: direction == Axis.horizontal
                  ? Offset(currentPos, crossOffset)
                  : Offset(crossOffset, currentPos),
              size: direction == Axis.horizontal
                  ? Size(mainSize, crossSize)
                  : Size(crossSize, mainSize),
            ),
          );

          currentPos += mainSize + spacing + gap;
        }

        final totalMainSize = (currentPos - spacing - gap).clamp(0.0, mainMax);
        final finalSize = direction == Axis.horizontal
            ? Size(totalMainSize, maxCrossSize)
            : Size(maxCrossSize, totalMainSize);

        return Layout(
          size: constraints.constrain(finalSize),
          children: positionedChildren,
        );
      },
    );
  }
}

class Row extends Flex {
  const Row({
    super.key,
    super.mainAxisAlignment,
    super.crossAxisAlignment,
    super.gap,
    required super.children,
  }) : super(direction: Axis.horizontal);
}

class Column extends Flex {
  const Column({
    super.key,
    super.mainAxisAlignment,
    super.crossAxisAlignment,
    super.gap,
    required super.children,
  }) : super(direction: Axis.vertical);
}
