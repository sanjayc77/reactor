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
      delegate: PaddingLayoutDelegate(padding),
    );
  }
}

class PaddingLayoutDelegate extends LayoutDelegate {
  final EdgeInsets padding;

  const PaddingLayoutDelegate(this.padding);

  @override
  get props => (padding,);

  @override
  Layout performLayout(BoxConstraints constraints, List<Layout> children) {
    if (children.isEmpty) {
      return Layout(size: padding.collapsedSize);
    }
    final childLayout = children.first;
    final size = ui.Size(
      childLayout.size.width + padding.left + padding.right,
      childLayout.size.height + padding.top + padding.bottom,
    );
    return Layout(
      size: size,
      children: [
        childLayout.copyWith(offset: ui.Offset(padding.left, padding.top)),
      ],
    );
  }
}
