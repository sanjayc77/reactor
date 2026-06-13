import 'package:flutter_test/flutter_test.dart';
import 'package:reactor_ui/reactor_ui.dart';

void main() {
  testWidgets('TextStyle.height affects paragraph height', (tester) async {
    Layout? normalLayout;
    Layout? tallLayout;

    final reconciler1 = reconcile(
      Gather<Layout>(
        children: const [
          Text('Line 1\nLine 2', style: TextStyle(fontSize: 20.0, height: 1.0)),
        ],
        then: (results) {
          if (results.isNotEmpty) normalLayout = results.first;
          return null;
        },
      ),
      (update) {},
    );
    reconciler1.reconcile();

    final reconciler2 = reconcile(
      Gather<Layout>(
        children: const [
          Text('Line 1\nLine 2', style: TextStyle(fontSize: 20.0, height: 2.0)),
        ],
        then: (results) {
          if (results.isNotEmpty) tallLayout = results.first;
          return null;
        },
      ),
      (update) {},
    );
    reconciler2.reconcile();

    expect(
      tallLayout!.size.height,
      closeTo(normalLayout!.size.height * 2, 5.0),
    );
  });

  testWidgets('letterSpacing affects paragraph width', (tester) async {
    Layout? normalLayout;
    Layout? spacedLayout;

    final reconciler1 = reconcile(
      Gather<Layout>(
        children: const [
          Text('ABC', style: TextStyle(fontSize: 20.0, letterSpacing: 0.0)),
        ],
        then: (results) {
          if (results.isNotEmpty) normalLayout = results.first;
          return null;
        },
      ),
      (update) {},
    );
    reconciler1.reconcile();

    final reconciler2 = reconcile(
      Gather<Layout>(
        children: const [
          Text('ABC', style: TextStyle(fontSize: 20.0, letterSpacing: 10.0)),
        ],
        then: (results) {
          if (results.isNotEmpty) spacedLayout = results.first;
          return null;
        },
      ),
      (update) {},
    );
    reconciler2.reconcile();

    // ABC has 3 characters. 2 gaps between them.
    expect(
      spacedLayout!.size.width,
      greaterThan(normalLayout!.size.width + 10),
    );
  });
}
