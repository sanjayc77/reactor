# Reconciliation Engine

The Reconciler is the heart of Reactor. It implements a **Fiber-based** architecture that enables interruptible rendering (conceptually) and efficient updates via a dual-tree system.

## The Fiber Data Structure

The `Fiber` node (`lib/src/reconciler.dart`) is a mutable object that represents a component's place in the data flow.

```dart
// lib/src/reconciler.dart
class Fiber {
  Component component; // The immutable input
  
  // Tree Links
  Fiber? parent;
  Fiber? child;
  Fiber? sibling;
  
  // Dual-Tree Link
  Fiber? alternate;    // Link to the same node in the previous frame
  
  // State
  List<HookState> hooks = [];
  EffectTag? effectTag; // placement, update, deletion
}
```

## Dual-Tree Architecture (Double Buffering)

Reactor maintains two trees at any point in time:
1.  **Current Tree**: The tree currently displayed on the screen.
2.  **Work-in-Progress (WIP) Tree**: The tree we are essentially building off-screen.

Reconciliation happens in the WIP tree. We clone nodes from the Current tree to the WIP tree, apply updates, and only when the WIP tree is fully complete do we "swap" them by making the WIP tree the new Current tree.

## The Work Loop

The reconciliation process relies on a loop that processes one Fiber at a time (`_performUnitOfWork`), rather than a recursive function stack. This allows the work to be potentially paused or aborted (though currently synchronous).

```mermaid
graph TD
    Start((Start)) --> Next{_nextUnitOfWork?}
    Next -- Yes --> Perform[performUnitOfWork]
    Perform --> Child{Has Child?}
    Child -- Yes --> ReturnChild[Return Child]
    Child -- No --> Sibling{Has Sibling?}
    Sibling -- Yes --> ReturnSibling[Return Sibling]
    Sibling -- No --> Parent[Go to Parent]
    Parent --> Sibling
    ReturnChild --> Next
    ReturnSibling --> Next
    Next -- No --> Commit[Commit Root]
```

#### Code Reference
- **`_workLoop()`** (`lib/src/reconciler.dart:120`): Drives the loop.
- **`_performUnitOfWork(fiber)`** (`lib/src/reconciler.dart:132`): Processes a single fiber (calls `render`, reconciles children).

## Bailout Mechanism (Optimization)

Reactor is extremely aggressive about optimization. Before rendering a component, it checks if it can skip the work entirely.

**The Check (`lib/src/reconciler.dart:144`):**
```dart
if (fiber.alternate != null &&
    identical(fiber.component, fiber.alternate!.component) && // Configuration did not change (Ref Equality)
    !fiber.alternate!.forceUpdate) {                          // No local state update
      // BAILOUT
}
```

1.  **Reference Equality**: We check `identical(oldComponent, newComponent)`. Since components are deeply immutable and typically `const`, this is a very fast O(1) check.
2.  **State Check**: We ensure no `setState` triggered a force update on this node.
3.  **Child Work**: Even if we bailout of *rendering* this component, we might still need to visit its children if a descendant triggered an update (`hasChildWork` flag).

## The Commit Phase

Once the entire WIP tree is built, we enter the **Commit Phase**. This is where side-effects happen.

1.  **Deletions**: We traverse fibers marked for deletion and run their cleanup effects (`lib/src/reconciler.dart:379`).
2.  **Placements/Updates**: We run `useEffect` hooks (`lib/src/reconciler.dart:387`).
3.  **Swap**: The WIP root becomes the Current root (`_currentRoot = _wipRoot`).

```mermaid
sequenceDiagram
    participant Reconciler
    participant Fiber
    participant Hook

    Reconciler->>Fiber: _commitWork(fiber)
    alt is Deletion
        Fiber->>Hook: Run Cleanup (Unmount)
    else is Update
        Fiber->>Hook: Run Cleanup (Previous Effect)
        Fiber->>Hook: Run Effect (New)
    end
```
