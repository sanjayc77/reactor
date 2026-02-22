# No-Op Hooks in `use.gpu`

## Overview

In `use.gpu`'s Live reactivity system, **No-Hooks** are a mechanism that allows for conditional hook usage and early returns within components. This is a significant departure from standard React rules, which strictly forbid calling hooks inside loops, conditions, or nested functions.

## The Problem with React Hooks

React relies on the **order of execution** to map hook calls to their internal state slots. If a component renders `useState` in the first pass but skips it in the second (e.g., due to an `if` statement), React loses track of which state belongs to which hook, leading to hard-to-debug errors and state corruption.

Consequently, React enforces two strict rules:
1.  **Don't call Hooks inside loops, conditions, or nested functions.**
2.  **Only call Hooks from React function components.**

This often forces developers to structure code awkwardly, moving conditional logic *inside* the hooks or splitting components entirely.

## The Live Solution: No-Hooks

`use.gpu` maintains the "execution order matters" constraint but introduces **No-Hooks** to handle deviations in that order safely. Every built-in hook (like `useMemo`, `useState`) has a corresponding "No-Op" version (like `useNoMemo`, `useNoState`).

### functionality

A "No-Hook" explicitly tells the runtime: *"I am skipping the hook that usually occupies this slot."*

When a No-Hook is called:
1.  **State Cleanup**: It clears any state previously stored in that slot (setting it to `undefined`).
2.  **Resource Disposal**: It triggers cleanup for any associated resources (e.g., unsubscribing from a context, disposing of a resource).
3.  **Slot Alignment**: It advances the hook pointer, keeping subsequent hooks aligned with their correct state slots.

This allows you to safely write code like:

```typescript
if (condition) {
  const value = useMemo(() => expensiveCalculation(), [deps]);
} else {
  useNoMemo(); // Explicitly clear the slot
}
```

### Implicit Cleanup on Early Return

Additionally, `use.gpu` supports **Early Returns**. If a component returns before calling all its hooks, the runtime automatically invokes the "No-Hook" logic for every remaining hook that was present in the previous render.

```typescript
if (!backend) return null; // Implicit useNoHooks() for everything below

const texture = useTexture(backend); // Safely cleaned up if we return early
```

## Conceptual Design

Think of a component's state as a linear tape of **slots**.

**Render 1:**
`[ Slot 0: useMemo (A) ] [ Slot 1: useState (B) ] [ Slot 2: useEffect (C) ]`

**Render 2 (Conditional Skip):**
If we just skipped Slot 0 in React, Slot 1 would try to read Slot 0's data.
In `use.gpu`, we fill Slot 0 with a "blank":

`[ Slot 0: useNoMemo (Empty) ] [ Slot 1: useState (B) ] [ Slot 2: useEffect (C) ]`

The `useNoMemo` ensures that Slot 0 is wiped and the pointer moves to Slot 1, so `useState` still finds its correct data.

**Render 3 (Early Return):**
If we return after Slot 0:

`[ Slot 0: useMemo (A) ] ... (Implicit Cleanup)`

The runtime sees that Slots 1 and 2 were used previously but not reached this time. It iterates over them and calls `useNoState` and `useNoEffect` respectively, ensuring resources are freed.

## Implementation Details

The implementation resides primarily in `packages/live/src/hooks.ts` and `packages/live/src/fiber.ts`.

### 1. State Management (`hooks.ts`)

Hooks access the fiber's state array and a `pointer` index. The `pushState` function advances this pointer.

```typescript
// packages/live/src/hooks.ts
export const useNoHook = (hookType: Hook) => () => {
  const fiber = useFiber();
  const i = pushState(fiber, hookType);
  const {state} = fiber;
  
  // Clear the state slots
  state![i] = undefined;
  state![i + 1] = undefined;
};

export const useNoMemo = useNoHook(Hook.MEMO);
```

### 2. Automatic Cleanup (`fiber.ts`)

When a component finishes rendering, `exitFiber` is called. This function invokes `discardState`, which handles the "trailing" hooks in case of an early return.

```typescript
// packages/live/src/fiber.ts
export const exitFiber = <F extends ArrowFunction>(fiber: LiveFiber<F>) => {
  discardState(fiber);
  setCurrentFiber(null);
}
```

### 3. `discardState` Logic (`hooks.ts`)

`discardState` checks if the fiber's pointer reached the end of the state array. If not, it iterates through the remaining slots and calls the appropriate cleanup.

```typescript
// packages/live/src/hooks.ts
export const discardState = <F extends Function>(fiber: LiveFiber<F>) => {
  const {state, pointer} = fiber;
  
  if (state.length) while (fiber.pointer < state.length) {
    const type = state[fiber.pointer];
    switch (type) {
      case Hook.RESOURCE:
        useNoResource(); 
        break;
      case Hook.CONTEXT:
        // ... cleanup context subscription
        break;
      default:
        useNoHook(type)();
        break;
    }
  }
  // Truncate state array to current usage
  state.length = pointer;
}
```

This elegant system provides the best of both worlds: the mental model of simple function execution and the performance/persistence benefits of React-style hooks, without the fragility of strict ordering rules.
