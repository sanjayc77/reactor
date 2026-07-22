import 'package:flutter/services.dart';
import 'text_state.dart';

/// Bridges the Reactor editor state with the platform's text input (IME).
///
/// Implements [DeltaTextInputClient] to receive editing deltas from the OS and
/// push state updates back to keep predictive text and magnifying glasses
/// aligned.
class ReactorTextInputClient implements DeltaTextInputClient {
  TextInputConnection? _connection;
  int _currentTextLength = 0;

  /// Callback invoked when the platform IME sends editing deltas.
  final void Function(List<TextMutation> mutations) onMutations;

  /// Callback invoked when the platform IME triggers an input action (e.g.
  /// Done).

  final void Function(TextInputAction action)? onAction;

  ReactorTextInputClient({required this.onMutations, this.onAction});

  /// Opens the connection to the native OS keyboard/IME.
  void attach(
    EditorStateSnapshot state, {
    TextInputConfiguration? configuration,
  }) {
    _currentTextLength = state.text.length;
    _connection = TextInput.attach(
      this,
      configuration ??
          const TextInputConfiguration(
            inputType: TextInputType.text,
            inputAction: TextInputAction.done,
            enableDeltaModel: true,
          ),
    );
    _connection?.show();
    synchronize(state);
  }

  /// Pushes the current Reactor state up to the OS IME.
  void synchronize(EditorStateSnapshot state) {
    _currentTextLength = state.text.length;
    _connection?.setEditingState(
      TextEditingValue(
        text: state.text,
        selection: TextSelection(
          baseOffset: state.selectionBase,
          extentOffset: state.selectionExtent,
        ),
        composing: state.composingStart >= 0
            ? TextRange(start: state.composingStart, end: state.composingEnd)
            : TextRange.empty,
      ),
    );
  }

  /// Closes the connection to the native keyboard.
  void detach() {
    _connection?.close();
    _connection = null;
  }

  /// Whether there is currently an active keyboard connection.
  bool get isAttached => _connection != null;

  @override
  void updateEditingValue(TextEditingValue value) {
    onMutations([
      ReplaceRange(
        value.text,
        0,
        _currentTextLength,
        selectionBase: value.selection.baseOffset,
        selectionExtent: value.selection.extentOffset,
        composingStart: value.composing.start,
        composingEnd: value.composing.end,
      ),
    ]);
    _currentTextLength = value.text.length;
  }

  @override
  void updateEditingValueWithDeltas(List<TextEditingDelta> deltas) {
    final mutations = <TextMutation>[];
    for (final delta in deltas) {
      if (delta is TextEditingDeltaInsertion) {
        mutations.add(
          InsertText(
            delta.textInserted,
            delta.insertionOffset,
            selectionBase: delta.selection.baseOffset,
            selectionExtent: delta.selection.extentOffset,
            composingStart: delta.composing.start,
            composingEnd: delta.composing.end,
          ),
        );
      } else if (delta is TextEditingDeltaDeletion) {
        mutations.add(
          DeleteRange(
            delta.deletedRange.start,
            delta.deletedRange.end,
            selectionBase: delta.selection.baseOffset,
            selectionExtent: delta.selection.extentOffset,
            composingStart: delta.composing.start,
            composingEnd: delta.composing.end,
          ),
        );
      } else if (delta is TextEditingDeltaReplacement) {
        mutations.add(
          ReplaceRange(
            delta.replacementText,
            delta.replacedRange.start,
            delta.replacedRange.end,
            selectionBase: delta.selection.baseOffset,
            selectionExtent: delta.selection.extentOffset,
            composingStart: delta.composing.start,
            composingEnd: delta.composing.end,
          ),
        );
      } else if (delta is TextEditingDeltaNonTextUpdate) {
        mutations.add(
          UpdateSelection(
            selectionBase: delta.selection.baseOffset,
            selectionExtent: delta.selection.extentOffset,
            composingStart: delta.composing.start,
            composingEnd: delta.composing.end,
          ),
        );
      }
    }
    if (mutations.isNotEmpty) {
      onMutations(mutations);
    }
  }

  @override
  void performAction(TextInputAction action) {
    onAction?.call(action);
  }

  /// Fallback for all other interface methods (including didChangeInputControl,
  /// insertContent, performSelector, etc.) to keep the class compatible with
  /// future additions to the Flutter SDK interface without compile errors.
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
