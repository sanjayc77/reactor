import 'dart:ui' as ui;

import 'package:reactor_ui/reactor_ui.dart';
import 'render.dart';

class Opacity extends StatelessWidget {
  final double opacity;
  final Component child;

  const Opacity({super.key, required this.opacity, required this.child});

  @override
  get props => (opacity, child);

  @override
  Component? build() {
    return Render(
      child: child,
      measure: (children) {
        if (children.isEmpty) return const Layout(size: ui.Size.zero);
        return children.first.copyWith(opacity: opacity);
      },
    );
  }
}
