# Reconciliation Engine

Reactor uses a **synchronous single-pass reconciliation** engine inspired by the "Live" architecture of [use.gpu](https://usegpu.live). This design prioritizes high-performance 3D scene graphs and reactive UI by minimizing object allocations and leveraging topological ordering.

## Architecture Overview

Unlike classic React, which uses double-buffering (current vs. work-in-progress trees), Reactor reconciles the fiber tree **in-place** using a single pass. 

### Key Principles
*   **Topological Ordering**: Updates are processed in order of fiber depth to prevent "double-renders" where a parent and child are both marked dirty.
*   **Synchronous Execution**: The reconciler runs to completion in a single call, ensuring the tree is always in a consistent state.
*   **Continuation-Based Reductions**: Complex data flows (like spatial gathering) are handled via "Resume" fibers that execute after their children have completed.

---

## The Fiber Node

The `Fiber` node (`lib/src/fiber.dart`) represents a component's instantiation in the tree. It is a long-lived, mutable object that maintains identity across renders.

```dart
class Fiber {
  final int id;
  Component component; // The immutable blueprint
  
  // Tree Topology
  Fiber? parent;
  List<Fiber> children = [];
  Fiber? next;       // Continuation fiber (e.g. for Gather/Capture)

  // State & Metadata
  int depth;         // Used for topological sorting
  int index;         // Child index for O(1) comparison
  bool isDirty;      // Flagged for update
  
  List<HookState> hooks = [];
  FiberContext context; // Scoped context values
  YeetState? yeets;     // Spatial reduction scope
}
```

---

## Reconciliation Workflow

Reconciliation is triggered by `setState` or external updates. The `Reconciler` processes a `_dirtyQueue` (a `SplayTreeSet` sorted by fiber depth).

### 1. The Work Loop
The loop pulls the shallowest dirty fiber from the queue and begins a recursive DFS traversal.

```mermaid
graph TD
    Start((reconcile)) --> Queue{Dirty Queue?}
    Queue -- Yes --> Pop[Pop shallowest Fiber]
    Pop --> RecFiber[reconcileFiber]
    RecFiber --> Exec[executeFiber]
    Exec --> Diff[reconcileChildren]
    Diff --> RecChild[Recursive reconcileFiber on children]
    RecChild --> RecNext[Recursive reconcileFiber on next continuation]
    RecNext --> Queue
    Queue -- No --> Effects[Execute Effect Queue]
    Effects --> Done((Done))
```

### 2. Diffing & Alignment (`_reconcileChildren`)
Reactor uses a standard keyed-diffing algorithm to align the existing `Fiber` children with the new `Component` blueprints returned by `render()`.
*   **Keyed Match**: Fibers with the same `key` and `runtimeType` are reused.
*   **Positional Match**: Unkeyed fibers are matched by index.
*   **Disposal**: Fibers that no longer have a matching component are recursively disposed of (cleaning up resources and effects).

---

## Optimization: Bailout Strategy

Reactor is extremely aggressive about skipping work. A subtree is bailed out if:

1.  **Reference Equality**: `identical(oldComponent, newComponent)`. This is the fastest path, enabled by `const` constructors.
2.  **Value-Based Equality**: If not identical, Reactor checks `oldComponent == newComponent`. Components can override `props` to return a **Record** for automatic value reconciliation.
3.  **Clean Flag**: The fiber is not marked `isDirty`.

```dart
// lib/src/reconciler.dart
void _reconcileFiber(Fiber fiber) {
  if (!fiber.isDirty) return; // BAILOUT
  
  // ... execute and reconcile children
}
```

---

## Spatial Reductions (Upward Flow)

Reactor supports upward data flow through `Gather` and `Capture` boundaries.

*   **Gather**: Aggregates values yielded by descendants using a reducer.
*   **Capture**: A keyed gathering mechanism using `Context` for logical routing.
*   **Continuations**: When a `Gather` component renders, it spawns a `Resume` fiber (`fiber.next`). This fiber waits until the main subtree is reconciled before running its own `then` callback with the aggregated results.

---

## Context & O(1) Propagation

Reactor uses stable **Ref** objects for context values. 
*   **Subscription**: `useContext` registers the current fiber as a dependent of the provider fiber.
*   **Notification**: When a provider's value changes, it directly marks all dependent fibers as dirty. 
*   **Bypass**: Because context is stored in shared `Ref` objects, updates propagate instantly to consumers even if intermediate parents have bailed out.

---

## Lifecycle & Side Effects

Reactor manages side effects (`useEffect`, `useResource`) via a global effect queue.
1.  **Reconciliation**: Components render and effects are added to the `_effectQueue`.
2.  **Commit**: After the tree is reconciled, the queue is processed.
3.  **Cleanup**: Previous effect cleanups run before new effects. `useResource` cleanups run immediately when a fiber is disposed.
