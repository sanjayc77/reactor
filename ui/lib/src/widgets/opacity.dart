import 'dart:ui';
import 'package:reactor_core/reactor_core.dart';
import 'framework.dart';
import 'widget.dart';

class Opacity extends StatelessWidget {
  final double opacity;
  final Component child;

  const Opacity({super.key, required this.opacity, required this.child});

  @override
  Component? build() {
    return Render(
      child: child,
      measure: (children) {
        if (children.isEmpty) return const Layout(size: Size.zero);
        return children.first.copyWith(opacity: opacity);
      },
    );
  }
}
