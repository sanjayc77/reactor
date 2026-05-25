import 'package:reactor_ui/reactor_ui.dart';

/// A generic widget that calls a [builder] function to produce its child.
///
/// This is useful for creating "dynamic holes" in a component tree, allowing
/// logic (like reading metrics or context) to re-execute during a
/// reconciliation pass even if the parent structure is stable.
class Builder extends StatelessWidget {
  final Component? Function() builder;

  const Builder({super.key, required this.builder});

  @override
  get props => (builder,);

  @override
  Map<String, dynamic> toDebugJSON() => {
        ...super.toDebugJSON(),
        'builder': builder.toString(),
      };

  @override
  Component? build() => builder();
}
