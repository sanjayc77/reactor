# Hook: `useContext`

`useContext` provides a mechanism to pass data through the component tree without having to pass props down manually at every level.

## Internal Mechanics

### 1. The Context Object
A `Context<T>` is a simple identity object holding a default value (`lib/src/context.dart`).

### 2. Propagation: `FiberContext`
Context values are propagated down the tree via the `Fiber.context` field, which holds an immutable `FiberContext` structure (`lib/src/reconciler.dart:623`).

- **Copy-on-Write**: When a `ContextProvider` renders, it "forks" the context (`fiber.context.fork()`). This creates a new map that shadows the parent's values.
- **Inheritance**: All children of that Provider inherit this new `FiberContext` automatically.

### 3. Dependency Tracking System
Reactor uses a centralized dependency tracking system (`Reconciler._dependencies`) to ensure efficient updates.

- **Storage**:
    - `_dependencies`: Map<ProviderFiber, Set<ConsumerFiber>>
    - `_precedents`: Map<ConsumerFiber, Set<ProviderFiber>>

**When `useContext` is called:**
1.  **Resolution**: It looks up the value in `Fiber.context`.
2.  **Subscription**: It looks up the *Provider Fiber* responsible for that value (`FiberContext.roots`).
3.  **Link**: It registers the current fiber as a dependency of that Provider Fiber (`_addDependency`).

**When Provider Updates:**
1.  **Comparison**: The Provider checks if its `value` prop has changed.
2.  **Notification**: If changed, it iterates over all subscribers in `_dependencies`.
3.  **Mark Dirty**: Each subscriber is marked dirty (`forceUpdate = true`), triggering them to re-render in the next pass.

```mermaid
graph TD
    Provider[ContextProvider] -->|Updates Value| Reconciler
    Reconciler -->|Lookup| Dependencies[Dependency Map]
    Dependencies -->|Find| ConsumerA[Component A]
    Dependencies -->|Find| ConsumerB[Component B]
    
    Reconciler -->|Mark Dirty| ConsumerA
    Reconciler -->|Mark Dirty| ConsumerB
    
    ConsumerA -->|Re-render| UpdateA[Receive New Value]
```
