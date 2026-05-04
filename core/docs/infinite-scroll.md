# Infinite Scrolling & State Persistence

In a virtualized infinite list, components are unmounted as they scroll out of the viewport to conserve memory and processing power. In **Reactor**, unmounting a `Fiber` normally destroys its associated hook state (`useState`, `useMemo`, `useEffect` cleanup).

When the user scrolls back, the component is remounted, but its local state is lost unless explicitly preserved. This document outlines four strategies for managing state persistence in infinite scrolling scenarios.

---

## 1. Source of Truth (Lifting State Up)

This is the standard pattern used in most reactive frameworks. The "essential" state for every item is stored in a parent component or a central store, indexed by a unique ID.

### Mechanism
- The List component maintains a `Map<String, ItemState>`.
- Item components are "stateless" or use hooks only for transient visual effects.
- When an item scrolls into view, the parent passes the relevant `ItemState` via props.

### Trade-offs
| Pro | Con |
| :--- | :--- |
| **Predictable**: Clear data flow and easy to debug. | **Memory**: The parent must hold state for *all* items, even those far off-screen. |
| **Serializable**: Easy to save/restore the entire list state to disk. | **Boilerplate**: Requires manual mapping of IDs to states. |
| **Stable**: State survives even if the entire list is unmounted. | **Re-render Risk**: Updating one item's state might trigger the whole list to re-render if not memoized. |

---

## 2. Spatial Stashing (Capture & Gather)

Reactor's **Spatial Reductions** allow data to flow *upward* through the tree. We can use this to "evacuate" state from a leaf node to a persistent boundary.

### Mechanism
- A `StateStash` component wraps the infinite list and provides a `Capture` boundary.
- Item components use `useCapture(stashContext, currentState)` to emit their state upwards.
- The `StateStash` boundary intercepts these "yeets" and maintains a cache.
- Upon remounting, the Item "pulls" its last known state from the stash via Context.

### Trade-offs
| Pro | Con |
| :--- | :--- |
| **Decoupled**: Items manage their own state logic but "back it up" automatically. | **Complexity**: Higher mental overhead to track upward data flows. |
| **Locality**: State logic stays inside the Item component. | **Consistency**: Risks "stale" state if the stash isn't cleared when items are deleted. |

---

## 3. Fiber Retention (Offscreen / Stashing)

Instead of truly unmounting a component, the virtualizer can "detach" its `Fiber` and move it into a "cold storage" pool.

### Mechanism
- The Host or a specialized `Offscreen` component prevents the reconciler from calling `dispose()` on a subtree.
- The Fiber is removed from the active tree but its state, effects, and DOM nodes (if applicable) are kept in memory.
- When the index scrolls back into view, the existing Fiber is re-attached to the tree.

### Trade-offs
| Pro | Con |
| :--- | :--- |
| **Instant**: No "remount" cost; animations and focus are preserved perfectly. | **Resource Heavy**: Keeps all nodes, hooks, and listeners alive. |
| **Transparent**: Items don't need to know they were "offscreen". | **Reconciler Complexity**: Requires explicit support for detached fiber lifecycles. |

---

## 4. Stable Ref Subscriptions

Reactor's Context system is optimized for high-frequency updates via stable `Ref` objects. We can use this to create "side-channels" for state.

### Mechanism
- The state is held in a `Ref` object provided via Context.
- Item components subscribe to specific fields in that Ref using `useContext`.
- Because updates to Refs are **O(1)** and don't require traversing the intermediate tree, the list remains highly performant even with hundreds of active subscriptions.

### Trade-offs
| Pro | Con |
| :--- | :--- |
| **O(1) Performance**: Ultra-fast updates bypassing the reconciliation tree. | **Non-Declarative**: Bypasses the standard prop-based "top-down" flow. |
| **Low Latency**: Ideal for animations or live data feeds. | **Debugging**: Harder to track state changes in standard dev-tools. |

---

## Summary Comparison

| Strategy | Implementation Effort | Performance (CPU) | Performance (Memory) | State Fidelity |
| :--- | :--- | :--- | :--- | :--- |
| **Lifting State** | Low | Medium | High | High |
| **Spatial Stash** | Medium | Medium | Medium | Medium |
| **Fiber Retention** | High | High | Low | Perfect |
| **Stable Refs** | Medium | Perfect | High | High |

> [!TIP]
> Use **Lifting State** for essential data (text, checkboxes). Use **Fiber Retention** for complex UI components with heavy initialization costs. Use **Stable Refs** for high-frequency visual updates (scroll position, progress bars).
