# Context Implementation in use.gpu

`use.gpu` implements the Context API using a **persistent data structure** approach (specifically path copying) to ensure O(1) lookups for consumers while maintaining efficient tree traversal.

## Core Data Structures

Every Fiber node (`LiveFiber`) holds a reference to a `FiberContext` object.

```typescript
// types.ts
export type LiveFiber<F> = {
  // ...
  context: FiberContext;
}

export type FiberContext = {
  values: Map<LiveContext<any>, ContextValue>;
  roots: Map<LiveContext<any>, FiberID>;
};
```

*   `values`: Maps the Context Object key to the current value.
*   `roots`: Maps the Context Object key to the ID of the Provider Fiber that introduced it (used for dependency tracking).

## Propagation Mechanism

Context propagation uses a **Copy-on-Write** strategy during the fiber tree construction.

### 1. Inheritance (Standard Components)
For standard components, the propagation is virtually zero-cost. The child simply inherits the reference to the parent's `FiberContext` object.

```typescript
// fiber.ts: makeFiber
const context = parent?.context ?? NO_CONTEXT;
```

*   **Cost**: Matrix pointer assignment. No new Maps are created.

### 2. Providing (Copy-on-Write)
When a component acts as a Provider, it creates a *new* generic context state. It clones the existing context maps from the parent and overwrites the specific value being provided.

```typescript
// fiber.ts: makeContextState
export const makeContextState = (..., parent: FiberContext, ...) => {
  // Shallow copy the parent's maps
  const values = new Map(parent.values);
  const roots = new Map(parent.roots);
  
  // Overwrite the specific context
  roots.set(context, root);
  values.set(context, { current: value, ... });
  
  return {values, roots};
};
```

*   **Cost**: O(C) where C is the number of active contexts, but this *only* occurs at Provider nodes, not every node.

## Lookup Mechanism (useContext)

Because the correct values were pre-calculated and propagated down the tree, retrieval is instantaneous.

```typescript
// hooks.ts: useContext
export const useContext = (context) => {
  const fiber = useFiber();
  
  // O(1) Lookup
  const value = fiber.context.values.get(context).current;
  
  // Dependency Tracking
  if (host) {
     const root = fiber.context.roots.get(context);
     host.depend(fiber, root);
  }
  
  return value;
}
```

*   **Ancestry Resolution**: Handled automatically by the map `set` operation during the Provider phase. The most deeply nested Provider overwrites the map entry, so `map.get()` always returns the closest ancestor's value.
*   **Cost**: O(1) lookup time.

## Dependency Tracking & Updates

`use.gpu` uses a **Subscription Model** to handle updates efficiently.

1.  **Tracking**: When `useContext` is consumed, the component registers a dependency on the **Provider's Fiber ID** (retrieved via the `roots` map).
2.  **Updating**: When a Provider updates its value, the Reconciler looks up all fibers dependent on that Provider's ID.
3.  **Scheduling**: It directly schedules those consuming fibers for a re-render.

This allows updates to "tunnel" directly from Provider to Consumer, jumping over intermediate components that do not need to re-render.

## Summary

| Operation | Complexity | Note |
| :--- | :--- | :--- |
| **Propagation (Normal)** | O(1) | Pointer assignment reference copy. |
| **Propagation (Provider)** | O(C) | Shallow copy of Map (where C = active contexts). |
| **Lookup (Consumer)** | O(1) | Map lookup. |
| **Update (Producer)** | O(N) | Notifies N direct consumers explicitly. |
