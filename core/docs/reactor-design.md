# Reactor: Technical Design Overview

**Reactor** is a platform-agnostic UI library for Dart, inspired by the "Live" reactive architecture of [use.gpu](https://usegpu.live/). It provides a declarative component model, a high-performance synchronous reconciler, and a system for managing side effects and spatial data flows.

Unlike Flutter or standard React, Reactor is optimized for **O(1) propagation** and **O(N) single-pass reconciliation**, making it ideal for 3D scene graphs and high-frequency UI updates.

---

## Core Concepts

### 1. Components & Props
Components are the immutable blueprints of the UI. Reactor leverages Dart 3 **Records** for advanced reconciliation.
- **Reference Bailout**: If two component references are `identical()`, the reconciler skips the entire subtree ($O(1)$).
- **Value Bailout**: If not identical, components can override the `props` getter to return a Record of their fields. The reconciler performs a value-based comparison of the Record to decide if a re-render is necessary.

```dart
class MyComponent extends Component {
  final String label;
  const MyComponent(this.label);

  @override
  get props => (label); // Enables automatic value-based reconciliation
}
```

### 2. Fibers
The **Fiber** is the internal unit of work. Fibers are persistent, mutable nodes that hold state, context, and topological links.
- **Topological Metadata**: Each fiber tracks its `depth` and `index` within its parent, enabling efficient $O(1)$ comparisons during sorting.
- **Continuations**: Fibers support a `next` pointer for "Resume" operations, allowing parent boundaries (like `Gather`) to re-render *after* their children have completed.

---

## High-Level Architecture

Reactor uses a **synchronous single-pass** reconciliation engine. Updates are processed in topological order using a priority queue to ensure correct data flow and prevent redundant work.

```mermaid
graph TD
    User([User Code]) -->|"setState()"| Schedule[Schedule Update]
    Schedule -->|Add to| Queue[Dirty Queue: SplayTreeSet]
    
    subgraph Reconciliation Pass
        Queue -->|Pop shallowest| Fiber[reconcileFiber]
        Fiber -->|DFS| Render[Component.render]
        Render -->|Diff| Children[reconcileChildren]
        Children -->|Recurse| Fiber
        Children -->|Aggregrate| Yeets[Yeet / Capture]
        Yeets -->|Continue| Next[Fiber.next]
    end
    
    Next -->|Post-Process| Effects[Run useEffect Queue]
```

---

## Documentation Map

For detailed implementation guides, refer to the following:

- **[Reconciliation Engine](reconciliation.md)**: Deep dive into the Fiber structure, topological sorting, and bailout optimizations.
- **Spatial Reductions**:
  - **Gather & Yeet**: Upward data flow and aggregation.
  - **Capture**: Keyed spatial boundaries using Context routing.
- **Hooks System**:
  - **[useState](hooks/use-state.md)**: Local state management.
  - **[useEffect](hooks/use-effect.md)**: Side effects and lifecycle.
  - **[useContext](hooks/use-context.md)**: O(1) dependency injection and propagation.
- **[Infinite Scrolling & State Persistence](infinite-scroll.md)**: Strategies for managing virtualization and state loss.
