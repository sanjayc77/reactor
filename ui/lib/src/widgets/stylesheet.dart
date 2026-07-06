import 'package:reactor_ui/reactor_ui.dart';

/// The stylesheet context key used to pass the active [StyleSheet] down the
/// component tree.
final styleSheetContext = createContext<StyleSheet?>(null, 'StyleSheetContext');

/// An interface for styling tags that can be merged with other tags of the
/// same type to resolve specificity.
abstract class MergeableTag<T> {
  /// Merges this tag with [other], with [other] taking precedence for non-null
  /// fields.
  T merge(T other);
}

/// An abstract stylesheet containing selectors mapped to [Style]s.
///
/// Implementations should override [getStyle] to resolve enums or string keys
/// to concrete style configurations.
abstract class StyleSheet {
  const StyleSheet();

  /// Returns the [Style] mapped to the given [selector].
  Style getStyle(Object selector);

  /// Resolves the most specific [WidgetTag] of type [T] for the given [style].
  ///
  /// Merges tags resolved from classes, element ID, and inline ad-hoc tags in
  /// specificity order (classes < element ID < inline tags).
  T? resolveTag<T extends WidgetTag>(Style style) {
    final matches = <T>[];

    // 1. General classes (lowest specificity)
    for (final className in style.classes) {
      matches.addAll(getStyle(className).tags.whereType<T>());
    }

    // 2. Unique element ID (overrides classes)
    if (style.id != null) {
      matches.addAll(getStyle(style.id!).tags.whereType<T>());
    }

    // 3. Inline ad-hoc tags (highest specificity)
    matches.addAll(style.tags.whereType<T>());

    if (matches.isEmpty) return null;

    T result = matches.first;
    for (int i = 1; i < matches.length; i++) {
      final next = matches[i];
      if (result is MergeableTag<T>) {
        result = (result as MergeableTag<T>).merge(next);
      } else {
        result = next; // Fallback: last one wins
      }
    }
    return result;
  }
}

/// A wrapper component that queries the stylesheet and wraps its child with the
/// resolved layout and styling tags.
class Styled extends Component {
  final Style style;
  final Component child;

  const Styled({super.key, required this.style, required this.child});

  @override
  get props => (style, child);

  @override
  Component? render() {
    final stylesheet = useContext(styleSheetContext);
    if (stylesheet == null) return child;

    // Collect all tags from stylesheet and inline
    final tags = <WidgetTag>[];
    for (final className in style.classes) {
      tags.addAll(stylesheet.getStyle(className).tags);
    }
    if (style.id != null) {
      tags.addAll(stylesheet.getStyle(style.id!).tags);
    }
    tags.addAll(style.tags);

    // Group and merge mergeable tags (like Tag) by type to avoid duplicate
    // wrapping
    final resolvedTags = <WidgetTag>[];
    final mergeableGroups = <Type, List<WidgetTag>>{};

    for (final tag in tags) {
      if (tag is MergeableTag) {
        mergeableGroups.putIfAbsent(tag.runtimeType, () => []).add(tag);
      } else {
        resolvedTags.add(tag);
      }
    }

    // Merge each group in specificity order and add to resolved list
    for (final entry in mergeableGroups.entries) {
      final group = entry.value;
      if (group.isEmpty) continue;
      var merged = group.first;
      for (int i = 1; i < group.length; i++) {
        merged = (merged as MergeableTag).merge(group[i]) as WidgetTag;
      }
      resolvedTags.add(merged);
    }

    // Apply resolved styling tags recursively from inside out
    Component result = child;
    for (final tag in resolvedTags.reversed) {
      result = tag.apply(result);
    }
    return result;
  }
}
