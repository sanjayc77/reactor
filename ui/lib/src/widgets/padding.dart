import 'dart:ui' as ui;

import 'package:reactor_ui/reactor_ui.dart';

class Padding extends StatelessWidget {
  final EdgeInsets padding;
  final Component child;

  const Padding({super.key, required this.padding, required this.child});

  @override
  get props => (padding, child);

  @override
  Map<String, dynamic> toDebugJSON() => {
        ...super.toDebugJSON(),
        'padding': padding.toString(),
      };

  @override
  Component? build() {
    final constraints = useContext(constraintsContext);
    final innerConstraints = constraints.deflate(padding);

    return Render(
      child: child,
      constraints: innerConstraints,
      measure: (childLayouts) {
        if (childLayouts.isEmpty) {
          return Layout(size: padding.collapsedSize);
        }
        final childLayout = childLayouts.first;
        final size = ui.Size(
          childLayout.size.width + padding.left + padding.right,
          childLayout.size.height + padding.top + padding.bottom,
        );
        return Layout(
          size: size,
          children: [
            childLayout.copyWith(offset: ui.Offset(padding.left, padding.top))
          ],
        );
      },
    );
  }
}
