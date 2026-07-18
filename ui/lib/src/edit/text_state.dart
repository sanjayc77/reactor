/// Represents the immutable state of a text editor session.
class EditorStateSnapshot {
  /// The full text content.
  final String text;

  /// The anchor point of the current selection.
  final int selectionBase;

  /// The moving end of the current selection.
  final int selectionExtent;

  /// The start index of the composing/IME region (-1 if none).
  final int composingStart;

  /// The end index of the composing/IME region (-1 if none).
  final int composingEnd;

  /// The horizontal scroll offset to keep the cursor visible in single-line
  /// inputs.
  final double scrollOffset;

  const EditorStateSnapshot({
    this.text = '',
    this.selectionBase = 0,
    this.selectionExtent = 0,
    this.composingStart = -1,
    this.composingEnd = -1,
    this.scrollOffset = 0.0,
  });

  /// Whether the selection is collapsed (acting as a cursor).
  bool get isCollapsed => selectionBase == selectionExtent;

  /// The normalized starting index of the selection.
  int get selectionStart =>
      selectionBase < selectionExtent ? selectionBase : selectionExtent;

  /// The normalized ending index of the selection.
  int get selectionEnd =>
      selectionBase < selectionExtent ? selectionExtent : selectionBase;

  /// Returns a copy of this state snapshot with updated values.
  EditorStateSnapshot copyWith({
    String? text,
    int? selectionBase,
    int? selectionExtent,
    int? composingStart,
    int? composingEnd,
    double? scrollOffset,
  }) {
    return EditorStateSnapshot(
      text: text ?? this.text,
      selectionBase: selectionBase ?? this.selectionBase,
      selectionExtent: selectionExtent ?? this.selectionExtent,
      composingStart: composingStart ?? this.composingStart,
      composingEnd: composingEnd ?? this.composingEnd,
      scrollOffset: scrollOffset ?? this.scrollOffset,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! EditorStateSnapshot) return false;
    return other.text == text &&
        other.selectionBase == selectionBase &&
        other.selectionExtent == selectionExtent &&
        other.composingStart == composingStart &&
        other.composingEnd == composingEnd &&
        other.scrollOffset == scrollOffset;
  }

  @override
  int get hashCode => Object.hash(
    text,
    selectionBase,
    selectionExtent,
    composingStart,
    composingEnd,
    scrollOffset,
  );

  @override
  String toString() {
    return 'EditorStateSnapshot(text: "$text", '
        'selection: [$selectionBase, $selectionExtent], '
        'composing: [$composingStart, $composingEnd], '
        'scroll: $scrollOffset)';
  }
}

/// Base class for all text editing mutations.
sealed class TextMutation {
  const TextMutation();
}

/// An insertion mutation.
class InsertText extends TextMutation {
  final String textInserted;
  final int insertionOffset;
  final int selectionBase;
  final int selectionExtent;
  final int composingStart;
  final int composingEnd;

  const InsertText(
    this.textInserted,
    this.insertionOffset, {
    required this.selectionBase,
    required this.selectionExtent,
    required this.composingStart,
    required this.composingEnd,
  });
}

/// A deletion mutation.
class DeleteRange extends TextMutation {
  final int start;
  final int end;
  final int selectionBase;
  final int selectionExtent;
  final int composingStart;
  final int composingEnd;

  const DeleteRange(
    this.start,
    this.end, {
    required this.selectionBase,
    required this.selectionExtent,
    required this.composingStart,
    required this.composingEnd,
  });
}

/// A replacement mutation.
class ReplaceRange extends TextMutation {
  final String replacementText;
  final int start;
  final int end;
  final int selectionBase;
  final int selectionExtent;
  final int composingStart;
  final int composingEnd;

  const ReplaceRange(
    this.replacementText,
    this.start,
    this.end, {
    required this.selectionBase,
    required this.selectionExtent,
    required this.composingStart,
    required this.composingEnd,
  });
}

/// A mutation representing selection or cursor updates.
class UpdateSelection extends TextMutation {
  final int selectionBase;
  final int selectionExtent;
  final int composingStart;
  final int composingEnd;

  const UpdateSelection({
    required this.selectionBase,
    required this.selectionExtent,
    this.composingStart = -1,
    this.composingEnd = -1,
  });
}

/// Applies a single [TextMutation] to the given [state] and returns a new
/// snapshot.

EditorStateSnapshot applyMutation(
  EditorStateSnapshot state,
  TextMutation mutation,
) {
  switch (mutation) {
    case InsertText(:final textInserted, :final insertionOffset):
      final before = state.text.substring(0, insertionOffset);
      final after = state.text.substring(insertionOffset);
      return state.copyWith(
        text: before + textInserted + after,
        selectionBase: mutation.selectionBase,
        selectionExtent: mutation.selectionExtent,
        composingStart: mutation.composingStart,
        composingEnd: mutation.composingEnd,
      );

    case DeleteRange(:final start, :final end):
      final before = state.text.substring(0, start);
      final after = state.text.substring(end);
      return state.copyWith(
        text: before + after,
        selectionBase: mutation.selectionBase,
        selectionExtent: mutation.selectionExtent,
        composingStart: mutation.composingStart,
        composingEnd: mutation.composingEnd,
      );

    case ReplaceRange(:final replacementText, :final start, :final end):
      final before = state.text.substring(0, start);
      final after = state.text.substring(end);
      return state.copyWith(
        text: before + replacementText + after,
        selectionBase: mutation.selectionBase,
        selectionExtent: mutation.selectionExtent,
        composingStart: mutation.composingStart,
        composingEnd: mutation.composingEnd,
      );

    case UpdateSelection(:final selectionBase, :final selectionExtent):
      return state.copyWith(
        selectionBase: selectionBase,
        selectionExtent: selectionExtent,
        composingStart: mutation.composingStart,
        composingEnd: mutation.composingEnd,
      );
  }
}

/// Applies a sequence of [TextMutation]s to the given [state] and returns the
/// final snapshot.

EditorStateSnapshot applyMutations(
  EditorStateSnapshot state,
  List<TextMutation> mutations,
) {
  var current = state;
  for (final mutation in mutations) {
    current = applyMutation(current, mutation);
  }
  return current;
}
