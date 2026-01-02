# Hook: `useState`

`useState` allows components to maintain local, mutable state across renders.

```dart
final (count, setCount) = useState(0, id: 'my-counter');
```

## Internal Mechanics

### 1. HookState Structure
Every hook is backed by a `HookState` object stored in `Fiber.hooks`.
```dart
// lib/src/reconciler.dart
class HookState {
  dynamic memoizedState; // For useState: The current value (T)
  Fiber? fiber;          // The fiber this hook belongs to
}
```

### 2. Reuse Logic
When a component re-renders, `useState` calls `_getWorkInProgressHook`.
- **Identity Maintenance**: It retrieves the existing `HookState` object from the `alternate` (previous) fiber.
- **Reference Persistence**: It reuses the exact same `HookState` object. This allows the state value to persist even though the Component instance is recreated.

### 3. The `setState` Trigger
The `setState` function returned by the hook is a closure that captures the `reconciler` instance and the `hook`.

**Flow (`lib/src/reconciler.dart:519`):**
1.  **Optimization Check**: If `newState == currentState`, return immediately.
2.  **Update State**: `hook.memoizedState = newState`.
3.  **Mark Dirty**: Call `reconciler._markDirty(hook.fiber)`.
    - This sets `fiber.forceUpdate = true`.
    - It walks up the tree setting `hasChildWork = true` on all ancestors.
4.  **Schedule Render**: Calls `reconciler.reconcile()` to start a new work loop.

```mermaid
graph LR
    User -->|setState| Hook[Update Hook State]
    Hook -->|markDirty| Fiber[Mark Fiber Dirty]
    Fiber -->|hasChildWork=true| Root[Mark Ancestors]
    Root -->|reconcile| Loop[Start Work Loop]
```
