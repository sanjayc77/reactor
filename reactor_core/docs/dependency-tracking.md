# Centralized Dependency Tracking in use.gpu

`use.gpu` employs a **centralized dependency tracking system** managed by the Host, rather than storing subscription lists directly on Provider Fiber nodes. This architecture decouples the state of the component tree from the state of the reactive data flow.

## Rationale

1.  **Fiber Leanness**: Keeping the `LiveFiber` object small and focused on tree structure and render state.
2.  **Decoupling**: The act of tracking dependencies (a reactive concern) is separated from the act of rendering (a structural concern).
3.  **Cross-Cutting Concerns**: A centralized map makes it easier to implement features like the Inspector/DevTools, which need to visualize "who depends on what" without crawling the entire tree.
4.  **Memory Efficiency**: Sets are allocated only for active dependency relationships, rather than initializing subscriber structures on every Provider fiber.

## Logic

The core data structure is a simple bidirectional mapping managed by `makeDependencyTracker` in `util.ts`.

It maintains two primary maps:
*   **Dependencies (Forward)**: `Provider ID -> Set<Consumer Fiber>`
    *   "When this Provider updates, who needs to re-render?"
*   **Precedents (Backward)**: `Consumer Fiber -> Set<Provider ID>`
    *   "Who does this Consumer depend on?" (Used for cleaning up subscriptions on unmount).

## Implementation Details

### Data Structure (`util.ts`)

```typescript
const dependencies = new Map<number, Set<LiveFiber<any>>>();
//                          ^ ProviderID (number)
//                                  ^ Set of Subscribers
```

### Registration (`useContext`)

When a component consumes a context using `useContext`, it registers the dependency with the Host:

```typescript
// hooks.ts
host.depend(fiber, providerID);
```

This adds the `fiber` to the Set associated with `providerID` in the centralized map.

### Invalidation (`fiber.ts`)

When a fiber updates, the Reconciler checks if that fiber is a dependency root (i.e., if it is tracked in the map).

```typescript
// fiber.ts: bustFiberDeps
export const bustFiberDeps = (fiber) => {
  const { host } = fiber;
  if (host) {
    // Look up subscribers in centralized map
    const subscribers = host.traceDown(fiber);
    
    // Schedule them for update
    for (const sub of subscribers) {
       host.visit(sub);
       bustFiberMemo(sub);
    }
  }
}
```

### Cleanup (`hooks.ts`)

When a consumer fiber is unmounted or re-renders (potentially dropping a dependency):

1.  The `useContext` hook tracks a cleanup task: `() => host.undepend(fiber, root)`.
2.  The `HostInterface` runs this task, removing the fiber from the centralized Set.

## Summary

This "Side-Loaded" architecture ensures efficiently targeted updates (O(N) where N is subscriber count) without polluting the component tree traversal logic with reactivity management.
