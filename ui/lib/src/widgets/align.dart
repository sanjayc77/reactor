import 'dart:ui';

import 'package:reactor_ui/reactor_ui.dart';

class Align extends StatelessWidget {
  final Alignment alignment;
  final Component? child;
  final double? widthFactor;
  final double? heightFactor;

  const Align({
    super.key,
    this.alignment = Alignment.center,
    this.child,
    this.widthFactor,
    this.heightFactor,
  });

  @override
  get props => (alignment, child, widthFactor, heightFactor);

  @override
  Map<String, dynamic> toDebugJSON() => {
    ...super.toDebugJSON(),
    'alignment': alignment.toString(),
    'widthFactor': widthFactor,
    'heightFactor': heightFactor,
  };

  @override
  Component? build() {
    final constraints = useContext(constraintsContext);

    return Render(
      child: child,
      constraints: constraints.loosen(),
      delegate: AlignLayoutDelegate(
        alignment: alignment,
        widthFactor: widthFactor,
        heightFactor: heightFactor,
      ),
    );
  }
}

class AlignLayoutDelegate extends LayoutDelegate {
  final Alignment alignment;
  final double? widthFactor;
  final double? heightFactor;

  const AlignLayoutDelegate({
    required this.alignment,
    this.widthFactor,
    this.heightFactor,
  });

  @override
  get props => (alignment, widthFactor, heightFactor);

  @override
  Layout performLayout(BoxConstraints constraints, List<Layout> children) {
    if (children.isEmpty) {
      return Layout(
        size: constraints.constrain(
          Size(
            widthFactor != null ? 0 : double.infinity,
            heightFactor != null ? 0 : double.infinity,
          ),
        ),
      );
    }

    final childLayout = children.first;
    final size = constraints.constrain(
      Size(
        widthFactor != null
            ? childLayout.size.width * widthFactor!
            : (constraints.maxWidth == double.infinity
                  ? childLayout.size.width
                  : constraints.maxWidth),
        heightFactor != null
            ? childLayout.size.height * heightFactor!
            : (constraints.maxHeight == double.infinity
                  ? childLayout.size.height
                  : constraints.maxHeight),
      ),
    );

    final offset = alignment.resolve(
      Size(
        size.width - childLayout.size.width,
        size.height - childLayout.size.height,
      ),
    );

    return Layout(
      size: size,
      children: [childLayout.copyWith(offset: offset)],
    );
  }
}

class Center extends Align {
  const Center({super.key, super.widthFactor, super.heightFactor, super.child})
    : super(alignment: Alignment.center);
}
