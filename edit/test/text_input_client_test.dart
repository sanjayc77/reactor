import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_edit/reactor_edit.dart';

void main() {
  group('ReactorTextInputClient tests', () {
    test('Translates insertion delta to InsertText mutation', () {
      List<TextMutation>? receivedMutations;

      final client = ReactorTextInputClient(
        onMutations: (mutations) {
          receivedMutations = mutations;
        },
      );

      final delta = TextEditingDeltaInsertion(
        oldText: 'hello',
        textInserted: ' world',
        insertionOffset: 5,
        selection: const TextSelection.collapsed(offset: 11),
        composing: const TextRange(start: -1, end: -1),
      );

      client.updateEditingValueWithDeltas([delta]);

      expect(receivedMutations, isNotNull);
      expect(receivedMutations!.length, equals(1));
      expect(receivedMutations!.first, isA<InsertText>());

      final insertion = receivedMutations!.first as InsertText;
      expect(insertion.textInserted, equals(' world'));
      expect(insertion.insertionOffset, equals(5));
      expect(insertion.selectionBase, equals(11));
      expect(insertion.selectionExtent, equals(11));
      expect(insertion.composingStart, equals(-1));
      expect(insertion.composingEnd, equals(-1));
    });

    test('Translates deletion delta to DeleteRange mutation', () {
      List<TextMutation>? receivedMutations;

      final client = ReactorTextInputClient(
        onMutations: (mutations) {
          receivedMutations = mutations;
        },
      );

      final delta = TextEditingDeltaDeletion(
        oldText: 'hello world',
        deletedRange: const TextRange(start: 5, end: 11),
        selection: const TextSelection.collapsed(offset: 5),
        composing: const TextRange(start: -1, end: -1),
      );

      client.updateEditingValueWithDeltas([delta]);

      expect(receivedMutations, isNotNull);
      expect(receivedMutations!.length, equals(1));
      expect(receivedMutations!.first, isA<DeleteRange>());

      final deletion = receivedMutations!.first as DeleteRange;
      expect(deletion.start, equals(5));
      expect(deletion.end, equals(11));
      expect(deletion.selectionBase, equals(5));
      expect(deletion.selectionExtent, equals(5));
    });

    test('Translates replacement delta to ReplaceRange mutation', () {
      List<TextMutation>? receivedMutations;

      final client = ReactorTextInputClient(
        onMutations: (mutations) {
          receivedMutations = mutations;
        },
      );

      final delta = TextEditingDeltaReplacement(
        oldText: 'hello world',
        replacementText: 'there',
        replacedRange: const TextRange(start: 6, end: 11),
        selection: const TextSelection.collapsed(offset: 11),
        composing: const TextRange(start: -1, end: -1),
      );

      client.updateEditingValueWithDeltas([delta]);

      expect(receivedMutations, isNotNull);
      expect(receivedMutations!.length, equals(1));
      expect(receivedMutations!.first, isA<ReplaceRange>());

      final replacement = receivedMutations!.first as ReplaceRange;
      expect(replacement.replacementText, equals('there'));
      expect(replacement.start, equals(6));
      expect(replacement.end, equals(11));
      expect(replacement.selectionBase, equals(11));
      expect(replacement.selectionExtent, equals(11));
    });

    test('Translates non-text update delta to UpdateSelection mutation', () {
      List<TextMutation>? receivedMutations;

      final client = ReactorTextInputClient(
        onMutations: (mutations) {
          receivedMutations = mutations;
        },
      );

      final delta = TextEditingDeltaNonTextUpdate(
        oldText: 'hello world',
        selection: const TextSelection(baseOffset: 0, extentOffset: 11),
        composing: const TextRange(start: -1, end: -1),
      );

      client.updateEditingValueWithDeltas([delta]);

      expect(receivedMutations, isNotNull);
      expect(receivedMutations!.length, equals(1));
      expect(receivedMutations!.first, isA<UpdateSelection>());

      final update = receivedMutations!.first as UpdateSelection;
      expect(update.selectionBase, equals(0));
      expect(update.selectionExtent, equals(11));
    });

    test(
      'Translates updateEditingValue to ReplaceRange mutation using currentTextLength',
      () {
        List<TextMutation>? receivedMutations;

        final client = ReactorTextInputClient(
          onMutations: (mutations) {
            receivedMutations = mutations;
          },
        );

        // 1. Initial length synchronization
        client.synchronize(
          const EditorStateSnapshot(
            text: 'hello',
            selectionBase: 5,
            selectionExtent: 5,
          ),
        );

        // 2. Call updateEditingValue simulating a full-value IME replacement (e.g. typing ' world' on web)
        client.updateEditingValue(
          const TextEditingValue(
            text: 'hello world',
            selection: TextSelection.collapsed(offset: 11),
          ),
        );

        expect(receivedMutations, isNotNull);
        expect(receivedMutations!.length, equals(1));
        expect(receivedMutations!.first, isA<ReplaceRange>());

        final replacement = receivedMutations!.first as ReplaceRange;
        expect(replacement.replacementText, equals('hello world'));
        expect(replacement.start, equals(0));
        expect(replacement.end, equals(5)); // old text length
        expect(replacement.selectionBase, equals(11));
        expect(replacement.selectionExtent, equals(11));
      },
    );
  });
}
