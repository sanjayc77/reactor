import 'package:reactor_ui/reactor_ui.dart';

/// A widget that provides a default [TextStyle] to descendant [Text] widgets.
class DefaultTextStyle extends StatelessWidget {
  final TextStyle style;
  final Component child;

  const DefaultTextStyle({
    super.key,
    required this.style,
    required this.child,
  });

  @override
  get props => (style, child);

  @override
  Map<String, dynamic> toDebugJSON() => {
        ...super.toDebugJSON(),
        'style': style.toString(),
      };

  @override
  Component? build() {
    final parentStyle = useContext(defaultTextStyleContext);

    // Merge with parent style so properties cascade
    final effectiveStyle = parentStyle.merge(style);

    return ContextProvider(
      context: defaultTextStyleContext,
      value: effectiveStyle,
      child: child,
    );
  }

  /// Returns the [TextStyle] from the nearest [DefaultTextStyle] ancestor.
  ///
  /// This is a hook-based helper and must be called within a [build] method.
  static TextStyle of() {
    return useContext(defaultTextStyleContext);
  }
}
