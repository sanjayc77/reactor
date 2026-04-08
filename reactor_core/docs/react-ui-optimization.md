# Optimizing Functional Layout with Reconciliation

While `use.gpu` reconstructs the "Layout Tree" functionally every frame, it does *not* recompute it every frame. By leveraging React's **Reconciliation** and **Memoization** (`memo`, `useMemo`), we can achieve performance characteristics equal to or better than mutable Retained Mode systems (like Flutter's RenderObjects).

## The "Retained Fiber" Concept
In a mutable system, you have a persistent tree of heavy objects. You optimize by marking nodes as "Dirty" or "Clean".
In `use.gpu`, the **Fiber Tree** *is* that persistent structure.
*   **Dirty**: A fiber triggers a re-render.
*   **Clean**: A fiber renders `null` or returns the same result, and React *bails out*.

## Relayout Boundaries = `memo()`
In Flutter, a "Relayout Boundary" stops layout dirty propagation. In `use.gpu`, wrapping a component in `memo()` creates this boundary.

```typescript
const HeavyLayoutSection = memo(({ width, children }) => {
  // complex math...
  return ...
});
```

If the parent re-renders but passes the exact same `width` and `children`, this component **does not run**.
*   It does *not* re-measure itself.
*   It does *not* re-yeet.
*   The parent re-uses the *previous* yeeted value (persisted on the Fiber).

**Result**: Zero layout cost for stable subtrees.

## Granular Invalidation: Splitting Layout vs. Paint
A common performance pitfall is that changing a "Paint" property (color) triggers a "Layout" Recalculation.
We solve this using **Thunks** and `useMemo`.

### The Problem
```typescript
// BAD: Changing 'color' re-runs the layout calculation
const BadBox = ({ color, width }) => {
  return yeet({
    size: { width, height: 100 },
    visual: <rect color={color} ... /> 
  });
};
```

### The Solution: Layout Thunks
We can decouple the *Size* (which parents care about) from the *Visual* (which only the GPU cares about).

```typescript
// GOOD: Changing 'color' only updates the inner Thunk
const GoodBox = ({ color, width }) => {
  
  // 1. Memoize the Layout Data
  const layout = useMemo(() => ({
    width, height: 100
  }), [width]);

  // 2. Memoize the Visual Generaltor
  const render = useMemo(() => (
    <rect color={color} size={layout} />
  ), [color, layout]);

  // 3. Yeet
  // If 'width' is stable, 'layout' is stable.
  // We re-yeet a new 'render' function, but the PARENT layout logic 
  // can skip its math because 'layout.width' hasn't changed.
  return yeet({
    layout,
    render
  });
};
```

The parent's `gather` function can look check reference equality on `req.layout`:
```typescript
gather(children, (requests) => {
   // Optimization: Check if ANY layout intrinsics changed
   const needsRelayout = requests.some(r => r.layout !== prev.layout);
   
   if (!needsRelayout) {
      // Skip the Math! Just call the new render thunks with old cached positions.
      return requests.map((r, i) => <transform x={cachedX[i]}>{r.render()}</transform>);
   }
});
```

## Comparison: Functional vs. Retained

| Feature | Retained Mode (Flutter) | Functional Mode (`use.gpu`) |
| :--- | :--- | :--- |
| **State** | Mutable properties on object | Immutable Components + Hooks |
| **Updates** | Mark dirty -> Traverse | `setState` -> Reconcile |
| **Optimization** | Manual `shouldRelayout` | `memo()` (Automatic Reference Check) |
| **Boundaries** | Explicit `RelayoutBoundary` | Implicit via `memo` components |
| **Safety** | Risk of stale state if flags missed | Correct by default (Re-runs everything unless cached) |

## Conclusion
By treating Layout as a **Pure Function** of constraints and children, we gain:
1.  **Correctness**: No "dirty flag" bugs.
2.  **Performance**: `memo` gives us granular "Relayout Boundaries" for free.
3.  **Flexibility**: We can swap massive layout sub-systems just by changing a function return.
