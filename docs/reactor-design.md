# Reactor: Technical Design Overview

**Reactor** is a platform-agnostic UI library for Dart, inspired by React 16 (Fiber) and [use.gpu](https://usegpu.live/). It provides a declarative component model, a generic reconciler, and a system for managing side effects via hooks.

Unlike Flutter widgets, Reactor separates the *reconciliation* of the UI tree from the *rendering* to a specific target (DOM, Canvas, Terminal, etc.).

## Core Concepts

### 1. Components
Components are the immutable blueprints of the UI.
- **`@immutable`**: Components are configuration objects.
- **Reference Equality**: Reactor relies heavily on Dart's `const` canonicalization. If two component references are `identical()`, the reconciler skips the entire subtree (Bailout).

```dart
// lib/src/component.dart
@immutable
abstract class Component extends Iterable<Component> {
  const Component();
  Iterable<Component>? render();
}
```

### 2. Fibers
The **Fiber** is the internal unit of work. While components are immutable, Fibers are mutable nodes that hold the state, links to the tree structure, and side effects.

- **State**: Holds `hooks` (list of `HookState`).
- **Structure**: `parent`, `child`, `sibling`.
- **Relationship**: `alternate` points to the corresponding fiber in the previous frame.


## High-Level Architecture

The following diagram illustrates the lifecycle of a `render()` call.

```mermaid
graph TD
    User([User Code]) -->|"render(App)"| Reconciler
    Reconciler -->|Create Root Fiber| WipRoot[WIP Root Fiber]
    
    subgraph Reconciliation Loop
        WipRoot -->|Work Loop| UnitOfWork[Perform Unit of Work]
        UnitOfWork -->|"render()"| Component[Component]
        Component -->|Return Children| Diff[Diff / Reconcile]
        Diff -->|Update/Create Fibers| WipTree[Build WIP Tree]
        WipTree -->|Continue| UnitOfWork
    end
    
    UnitOfWork -->|Complete| Commit[Commit Phase]
    
    subgraph Commit Phase
        Commit -->|Run Effects| Effects[useEffect / Cleanup]
        Commit -->|Swap Trees| CurrentRoot[Current Root = WIP Root]
    end
```

## Documentation Map

For detailed implementation guides, refer to the following:

- **[Reconciliation Engine](reconciliation.md)**: Deep dive into the Fiber loop, Bailout optimization, and the Commit phase.
- **Hooks System**:
  - **[useState](hooks/use-state.md)**: Local state management.
  - **[useEffect](hooks/use-effect.md)**: Side effects and lifecycle.
  - **[useContext](hooks/use-context.md)**: Dependency injection and efficient propagation.
