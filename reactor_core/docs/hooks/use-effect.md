# Hook: `useEffect`

`useEffect` allows performing side effects (data fetching, subscriptions, timers) that are synchronized with the component lifecycle.

## Internal Mechanics

### 1. Effect Tags
`useEffect` logic is split between the "Render Phase" (scheduling) and the "Commit Phase" (execution).

- **Render Phase**: When `useEffect` is called, we compare dependencies.
- **Commit Phase**: The Reconciler checks `EffectTag` and hook flags to run the actual functions.

### 2. Dependency Tracking
Reactor implements an efficient dependency comparison mechanism (`_areDependenciesEqual` at `lib/src/reconciler.dart:557`).

```dart
// Logic Simplification
if (depsChanged) {
  hook.hasPendingEffect = true;
  hook.pendingEffect = effect;
}
```

### 3. Execution Flow

The sequence of operations during the Commit Phase (`_commitWork`) is critical for correctness.

**Scenario: Component Update**
1.  **Cleanup Old**: The *previous* effect's cleanup function (stored in `memoizedState`) is executed (`_runCleanup`).
2.  **Run New**: The *new* effect function is executed (`_runEffects`).
3.  **Store Cleanup**: The return value of the new effect (the cleanup function) is stored in `hook.memoizedState`.

**Scenario: Component Unmount**
1.  **Cleanup**: The current cleanup function is executed.

```mermaid
stateDiagram-v2
    [*] --> Render
    Render --> DepsCheck: Compare Dependencies
    DepsCheck --> Changed: Yes
    DepsCheck --> Unchanged: No
    
    state Commit {
        Changed --> RunCleanup: Run Previous Cleanup
        RunCleanup --> RunEffect: Run New Effect
        RunEffect --> StoreCleanup: Store New Cleanup Fn
    }
    
    Unchanged --> [*]
```
