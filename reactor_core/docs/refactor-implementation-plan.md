# Refactoring Reactor to Synchronous DFS & Fiber Lifecycle Hooks

This implementation plan focuses on optimizing Reactor's Reconciler by replacing the interruptible work-loop with a clean, recursive Depth-First Search (DFS) traversal. We are retaining the efficient `HookState` object model in Dart but formally encapsulating the rendering and destruction phases into intuitive lifecycle methods directly on the `Fiber` class (`enterFiber`, `executeFiber`, `exitFiber`). We will also abstract upward-flowing data (e.g. `useCapture`) into a formalized structural subscription model.

## Proposed Changes

### 1. Descriptive Fiber Lifecycle Methods (`reactor_core/lib/src/reconciler.dart`)

**[MODIFY]** `Fiber` structure: The hook lifecycle and active execution tracking will be moved entirely into methods on the `Fiber` itself, creating strict, easy-to-read semantics.

#### Resulting Code for `Fiber`:
```dart
class Fiber {
  Component component;
  List<HookState>? hooks;
  int hookIndex = 0;
  
  // ... relationships (child, sibling, parent) ...

  /// Starts the execution phase, resetting hook tracking.
  void enterFiber() {
    hookIndex = 0;
  }

  /// Evaluates the user component function to generate the next tree layer.
  Iterable<Component>? executeFiber() {
    return component.render();
  }

  /// Finalizes the execution phase, identifying abandoned hooks from early exits
  /// or conditional branches, and correctly runs their destructors/cleanups.
  void exitFiber() {
    if (hooks != null && hookIndex < hooks!.length) {
      // Discard and cleanup logic for hooks that were skipped this frame.
      for (int i = hookIndex; i < hooks!.length; i++) {
        final skippedHook = hooks![i];
        if (skippedHook.cleanup is Function) {
          skippedHook.cleanup!();
        }
        skippedHook.cleanup = null;
        skippedHook.memoizedState = null;
      }
      // Truncate the list physically to prevent future pollution
      hooks!.length = hookIndex; 
    }
  }
}
```

### 2. Synchronous DFS Traversal (`reactor_core/lib/src/reconciler.dart`)

**[MODIFY]** Remove interruptible state-machine logic (`_nextUnitOfWork`, `_performUnitOfWork`, `_workLoop`) completely in favor of direct DFS recursion. No confusing nomenclature like `flushMount`. It will purely consist of `reconcileNode` recursively drilling down its generated children.

#### Resulting Code for `Reconciler`:
```dart
class Reconciler {
  // Rather than managing a background work loop, we synchronously recurse
  void reconcileFiber(Fiber fiber) {
    // 1. Bailout checks...
    if (shouldBailout(fiber)) {
      cloneChildren(fiber);
      return; 
    }

    // 2. Clear old hooks context and prepare
    fiber.enterFiber();

    // 3. Render 
    _currentlyRenderingFiber = fiber;
    Iterable<Component>? newChildren = fiber.executeFiber();
    _currentlyRenderingFiber = null;

    // 4. Teardown skipped hooks (e.g., if a component hits an early return)
    // Runs IMMEDIATELY. No deferred commit queue.
    fiber.exitFiber();

    // 5. Diff arrays and build/unmount child Fibers
    // Unmounts also trigger immediate cleanup here instead of a separate commit pass.
    fiber.child = reconcileChildrenArray(fiber, fiber.alternate?.child, newChildren);

    // 6. Recurse downwards synchronously
    for (Fiber? child = fiber.child; child != null; child = child.sibling) {
      reconcileFiber(child); 
    }

    // 7. Complete Phase (bubble up Data / Yeet values)
    completeWork(fiber);
  }
}
```

### 3. Abstracting Yeet/Gather Tree-Flow

**[MODIFY]** 
Currently, `propagatedCaptures` mappings are deeply integrated into `Fiber`, aggregating heavy `Map` and `List` objects across every node. We will abstract this out. `useCapture` will be formalized as an event that directly climbs pointer relationships (`parent`) up to its designated receiver without forcing empty components in the middle to process maps natively during `completeWork`.

---

## Transition & Verification Plan 

We will transition the codebase incrementally. Each step must run cleanly against the `test/benchmark_reconciler.dart` suite to strictly block any performance regressions.

### Step 1: Synchronous DFS Traversal & Immediate Mode
**Goal**: Gut the state machine work loop in favor of straightforward recursion using `reconcileFiber`, and completely eliminate the deferred `_commitRoot` phase. 
**Implementation**: Rewrite `_workLoop` into direct `reconcileFiber(fiber)` execution. Remove `_commitWork()`. Fiber unmounts and cleanups run synchronously during the diffing and `exitFiber` stack unwind, relying on an abstraction (like `HostInterface` or `yeet`) to handle external DOM batching if needed later. 
**Verification**: Benchmark baseline (Scores must match or beat current).

### Step 2: Encapsulated Fiber Lifecycle (`enter`, `execute`, `exit`)
**Goal**: Migrate all ad-hoc array cleanup logic currently embedded in `_updateComponent` and `_cleanupUnclaimedHooks` directly into the `Fiber` class as strictly enforced bounded methods.
**Verification**: Ensure all cleanup logic currently testing in the system fires correctly without memory leaks or syntax degradation in benchmark scores.

### Step 3: Abstract Tree-Flow 
**Goal**: Extract the complex `Capture Boundary` bubbling mechanisms out of `Fiber` defaults to a targeted structural subscription model (`yeet` upwards rather than bubble mapping).
**Implementation**: Remove `propagatedCaptures` and `_aggregateCaptures` loops. Enable `useCapture` to natively verify tree paths efficiently.
**Verification**: The "Capture (1k)" benchmark score should significantly accelerate.

---
