import 'dart:async';
import 'package:reactor_core/reactor_core.dart';
import 'package:test/test.dart';

import 'utils.dart';

void main() {
  group('useFuture', () {
    test(
      'initializes with loading state and updates when future completes',
      () async {
        int renderCount = 0;
        AsyncValue<String>? lastAsyncValue;

        final completer = Completer<String>();

        Null componentFn(data) {
          renderCount++;
          final asyncVal = useFuture(completer.future);
          lastAsyncValue = asyncVal;
          return null;
        }

        int needsUpdateCount = 0;
        final reconciler = Reconciler(
          TestComponent(componentFn),
          (_) => needsUpdateCount++,
        );
        reconciler.reconcile();

        // Render 1: Loading
        expect(renderCount, 1);
        expect(lastAsyncValue, const AsyncLoading<String>());
        // Reset count to verify future completion triggers update
        needsUpdateCount = 0;

        // Complete the future
        completer.complete('hello');

        // Wait for microtasks
        await Future.delayed(Duration.zero);

        // Should have triggered an update request
        expect(needsUpdateCount, 1);

        // Manually pump the reconciler
        reconciler.reconcile();

        // Render 2: Data resolved
        expect(renderCount, 2);
        expect(lastAsyncValue, const AsyncData<String>('hello'));
      },
    );

    test('ignores stale future data if future instance changes', () async {
      int renderCount = 0;
      AsyncValue<String>? lastAsyncValue;

      late Completer<String> completer1;
      late Completer<String> completer2;

      Null componentFn(data) {
        renderCount++;
        final val = useFuture(data as Future<String>);
        lastAsyncValue = val;
        return null;
      }

      completer1 = Completer<String>();

      final reconciler = Reconciler(
        TestComponent(componentFn, completer1.future),
        (_) {},
      );
      reconciler.reconcile();

      expect(renderCount, 1);
      expect(lastAsyncValue, const AsyncLoading<String>());

      // Change to a new future BEFORE the first one completes
      completer2 = Completer<String>();
      reconciler.update(TestComponent(componentFn, completer2.future));
      reconciler.reconcile();

      expect(renderCount, 2);
      expect(lastAsyncValue, const AsyncLoading<String>());

      // Complete the old future
      completer1.complete('stale data');
      await Future.delayed(Duration.zero);
      reconciler.reconcile();

      // Should not have updated state or rendered again
      expect(renderCount, 2);
      expect(lastAsyncValue, const AsyncLoading<String>());

      // Complete the new future
      completer2.complete('fresh data');
      await Future.delayed(Duration.zero);
      reconciler.reconcile();

      expect(renderCount, 3);
      expect(lastAsyncValue, const AsyncData<String>('fresh data'));
    });
  });

  group('useAsync', () {
    test('only invokes callback once when keys are empty', () async {
      int callbackCount = 0;
      AsyncValue<String>? lastAsyncValue;

      Null componentFn(data) {
        final val = useAsync(() async {
          callbackCount++;
          return 'result';
        }, []);
        lastAsyncValue = val;
        return null;
      }

      final reconciler = Reconciler(TestComponent(componentFn), (_) {});
      reconciler.reconcile();

      expect(callbackCount, 1);
      expect(lastAsyncValue, const AsyncLoading<String>());

      // Force a re-render
      reconciler.update(TestComponent(componentFn));
      reconciler.reconcile();

      // Should not invoke again
      expect(callbackCount, 1);

      await Future.delayed(Duration.zero);
      reconciler.reconcile();

      expect(lastAsyncValue, const AsyncData<String>('result'));
    });

    test('re-invokes callback when keys change', () async {
      int callbackCount = 0;
      AsyncValue<String>? lastAsyncValue;

      Null componentFn(data) {
        final val = useAsync(() async {
          callbackCount++;
          return 'result $data';
        }, [data]);
        lastAsyncValue = val;
        return null;
      }

      final reconciler = Reconciler(TestComponent(componentFn, 1), (_) {});
      reconciler.reconcile();

      expect(callbackCount, 1);
      expect(lastAsyncValue, const AsyncLoading<String>());

      // Same key, shouldn't re-invoke
      reconciler.update(TestComponent(componentFn, 1));
      reconciler.reconcile();
      expect(callbackCount, 1);

      // Different key, should re-invoke
      reconciler.update(TestComponent(componentFn, 2));
      reconciler.reconcile();
      expect(callbackCount, 2);
      expect(lastAsyncValue, const AsyncLoading<String>());

      await Future.delayed(Duration.zero);
      reconciler.reconcile();
      expect(lastAsyncValue, const AsyncData<String>('result 2'));
    });
  });
}
