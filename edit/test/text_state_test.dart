import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_edit/reactor_edit.dart';

void main() {
  group('TextState tests', () {
    test('EditorStateSnapshot copyWith and properties', () {
      const state = EditorStateSnapshot(
        text: 'hello',
        selectionBase: 1,
        selectionExtent: 3,
        composingStart: 0,
        composingEnd: 4,
        scrollOffset: 10.0,
      );

      expect(state.isCollapsed, isFalse);
      expect(state.selectionStart, equals(1));
      expect(state.selectionEnd, equals(3));

      final state2 = state.copyWith(text: 'world');
      expect(state2.text, equals('world'));
      expect(state2.selectionBase, equals(1));

      final state3 = const EditorStateSnapshot(
        text: 'hello',
        selectionBase: 2,
        selectionExtent: 2,
      );
      expect(state3.isCollapsed, isTrue);
      expect(state3.selectionStart, equals(2));
      expect(state3.selectionEnd, equals(2));
    });

    test('InsertText mutation', () {
      const state = EditorStateSnapshot(
        text: 'hello',
        selectionBase: 5,
        selectionExtent: 5,
      );
      const mutation = InsertText(
        ' world',
        5,
        selectionBase: 11,
        selectionExtent: 11,
        composingStart: -1,
        composingEnd: -1,
      );
      final nextState = applyMutation(state, mutation);
      expect(nextState.text, equals('hello world'));
      expect(nextState.selectionBase, equals(11));
      expect(nextState.selectionExtent, equals(11));
    });

    test('DeleteRange mutation', () {
      const state = EditorStateSnapshot(
        text: 'hello world',
        selectionBase: 11,
        selectionExtent: 11,
      );
      const mutation = DeleteRange(
        5,
        11,
        selectionBase: 5,
        selectionExtent: 5,
        composingStart: -1,
        composingEnd: -1,
      );
      final nextState = applyMutation(state, mutation);
      expect(nextState.text, equals('hello'));
      expect(nextState.selectionBase, equals(5));
      expect(nextState.selectionExtent, equals(5));
    });

    test('ReplaceRange mutation', () {
      const state = EditorStateSnapshot(
        text: 'hello world',
        selectionBase: 11,
        selectionExtent: 11,
      );
      const mutation = ReplaceRange(
        'there',
        6,
        11,
        selectionBase: 11,
        selectionExtent: 11,
        composingStart: -1,
        composingEnd: -1,
      );
      final nextState = applyMutation(state, mutation);
      expect(nextState.text, equals('hello there'));
      expect(nextState.selectionBase, equals(11));
      expect(nextState.selectionExtent, equals(11));
    });

    test('UpdateSelection mutation', () {
      const state = EditorStateSnapshot(
        text: 'hello world',
        selectionBase: 5,
        selectionExtent: 5,
      );
      const mutation = UpdateSelection(selectionBase: 0, selectionExtent: 11);
      final nextState = applyMutation(state, mutation);
      expect(nextState.text, equals('hello world'));
      expect(nextState.selectionBase, equals(0));
      expect(nextState.selectionExtent, equals(11));
    });

    test('applyMutations chains operations', () {
      const state = EditorStateSnapshot(
        text: 'hello',
        selectionBase: 5,
        selectionExtent: 5,
      );
      final next = applyMutations(state, const [
        InsertText(
          ' world',
          5,
          selectionBase: 11,
          selectionExtent: 11,
          composingStart: -1,
          composingEnd: -1,
        ),
        DeleteRange(
          5,
          11,
          selectionBase: 5,
          selectionExtent: 5,
          composingStart: -1,
          composingEnd: -1,
        ),
        InsertText(
          ' there',
          5,
          selectionBase: 11,
          selectionExtent: 11,
          composingStart: -1,
          composingEnd: -1,
        ),
      ]);
      expect(next.text, equals('hello there'));
      expect(next.selectionBase, equals(11));
    });
  });
}
