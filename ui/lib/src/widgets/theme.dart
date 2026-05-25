import 'package:reactor_ui/reactor_ui.dart';

/// A widget that provides [ThemeData] to its descendants.
class Theme extends StatelessWidget {
  final ThemeData data;
  final Component child;

  const Theme({
    super.key,
    required this.data,
    required this.child,
  });

  @override
  get props => (data, child);

  @override
  Map<String, dynamic> toDebugJSON() => {
        ...super.toDebugJSON(),
        'theme': data.toString(),
      };

  @override
  Component? build() {
    return ContextProvider(
      context: themeContext,
      value: data,
      child: child,
    );
  }

  /// Returns the [ThemeData] from the nearest [Theme] ancestor.
  ///
  /// This is a hook-based helper and must be called within a [build] method.
  static ThemeData of() {
    return useContext(themeContext);
  }
}
