import 'package:reactor_ui/reactor_ui.dart';

class IgnorePointer extends StatelessWidget {
  final Component? child;
  final bool ignoring;

  const IgnorePointer({
    super.key,
    this.child,
    this.ignoring = true,
  });

  @override
  get props => (child, ignoring);

  @override
  Component? build() {
    return Render(
      hitTestable: !ignoring,
      child: child,
    );
  }
}
