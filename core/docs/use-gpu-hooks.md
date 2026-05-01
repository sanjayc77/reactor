# Live Hooks

`@use-gpu/live` provides a suite of hooks for managing state, memoization, resources, and tree-based data flow. These hooks are designed to work with the Fiber-based reconciliation engine.

## Core Hooks

### `useState<T>(initialState: T | (() => T)): [T, (newValue: T | ((prev: T) => T)) => void]`
Manages local state within a fiber.
- **Description**: Similar to React's `useState`. It persists a value across renders.
- **Problem solved**: Local state persistence and triggering re-renders on change.
- **Usage**:
  ```typescript
  const [count, setCount] = useState(0);
  const [data, setData] = useState(() => initializeData());
  ```

### `useMemo<T>(factory: () => T, dependencies: any[]): T`
Memoizes a computed value.
- **Description**: Re-evaluates the `factory` only when `dependencies` change.
- **Problem solved**: Avoiding expensive re-calculations on every render.
- **Usage**:
  ```typescript
  const expensiveValue = useMemo(() => compute(a, b), [a, b]);
  ```

### `useOne<T>(factory: () => T, dependency: any): T`
A specialized version of `useMemo` for a single dependency.
- **Description**: Uses a simple `!==` check on a single value instead of an array comparison.
- **Problem solved**: Micro-optimization for the common case of a single dependency.

### `useCallback<T extends Function>(callback: T, dependencies: any[]): T`
Memoizes a function reference.
- **Description**: Returns the same function instance unless `dependencies` change.
- **Problem solved**: Preventing unnecessary re-renders of child components that depend on function references.

### `useRef<T>(initialValue?: T): { current: T }`
Persists a mutable reference.
- **Description**: Returns a stable object with a `.current` property. Changing `.current` does not trigger a re-render.
- **Problem solved**: Accessing mutable state or DOM/Resource elements without triggering cycles.

---

## Resource & Async Hooks

### `useResource<R>(callback: (dispose: (f: Function) => void) => R, dependencies: any[]): R`
Binds to a resource with automatic cleanup.
- **Description**: The `callback` is executed immediately during render if `dependencies` change. It receives a `dispose` function to register a cleanup task.
- **Problem solved**: Immediate allocation of resources (like WebGPU buffers/textures) that must be available during the current render, with guaranteed cleanup when they are replaced or the component unmounts.
- **Usage**:
  ```typescript
  const texture = useResource((dispose) => {
    const t = device.createTexture(...);
    dispose(() => t.destroy());
    return t;
  }, [device]);
  ```

### `useAwait<T>(promiseFactory: () => Promise<T>, dependencies: any[]): [T | undefined, Error | undefined, boolean]`
Async wrapper for promises.
- **Description**: Executes a promise and tracks its state. Returns `[value, error, loading]`.
- **Problem solved**: Handling asynchronous data loading within a synchronous render cycle.

---

## Tree & Context Hooks

### `useContext<C>(context: LiveContext<C>): C`
Consumes a value from a `LiveContext`.
- **Description**: Retrieves the nearest provided value for a context. It establishes a dependency, so the fiber will re-render if the context value changes at the provider level.
- **Problem solved**: Deep prop drilling. It works even through `memo()` boundaries.

### `useCapture<C>(capture: LiveCapture<C>, value: C): void`
Teleports a value to an upstream capture point in $O(1)$ time.
- **Description**: Immediately inserts a `value` into a shared, mutable Map secretly injected downwards by the nearest `<Capture>` boundary.
- **Problem solved**: High-performance "Upstream" data flow. Unlike `yeet` (which slowly bubbles and merges arrays structurally across every level), **Capture wormholes**. It allows a parent to gather data from an entire massive subtree without paying the cost of intermediate array allocations.

---

## Advanced Hooks

### `useHooks<T>(factory: () => T, dependencies: any[] | number): T`
Scopes and memoizes a set of hook calls.
- **Description**: Executes the `factory` function in a nested hook scope.
- **Problem solved**: Calling hooks conditionally or inside closures/render props while maintaining their state. It is used internally by `memoArgs` and `memoProps`.

### `useVersion<T>(value: T): number`
Returns an incrementing version counter.
- **Description**: Every time `value` changes (checked via `!==`), the returned version number increments.
- **Problem solved**: Creating stable numeric keys or triggers that represent changes in complex objects.

### `useDouble<T>(factory: () => T, dependencies: any[]): [() => T, () => [T, T]]`
Provides a double-buffered mutable reference.
- **Description**: Returns `[swap, get]`. `get()` returns the current `[front, back]` buffers. `swap()` flips the buffers.
- **Problem solved**: Implementing feedback loops or animations where you need to read the state of the "previous frame" while writing the "next frame".

---

## Debug and Memoization Helpers

### `useLog(values: Record<string, any>): void`
Debug utility for tracking changes.
- **Description**: Logs the key-value pairs to the console whenever a value changes.
- **Problem solved**: Quick debugging of what values are changing and triggering re-renders.

### `memo<F>(f: F, isEqualOrName?: IsEqualProps | string): F` (alias for `memoProps`)
Memoizes a live component based on its props.
- **Description**: Prevents re-rendering of a component if its props haven't changed (shallow comparison).
- **Problem solved**: Avoiding unnecessary re-renders of the subtree when parent state changes but component props stay the same.

### `memoArgs<F>(f: F, isEqualOrName?: IsEqualArgs | string): F`
Memoizes a live function based on all its arguments.
- **Description**: Similar to `memo`, but works for functions with any number of arguments, comparing each argument shallowly.
- **Problem solved**: Memoizing generic functions or utilities that are called within the Live lifecycle.

---

## Implementation Details (Fiber & Reconciliation)

Live hooks are implemented using a state array on each `LiveFiber`. Each hook call consumes a fixed number of "slots" (defined by `STATE_SLOTS = 3`).

### Hook Storage
A `LiveFiber` maintains:
- `state: any[]`: An array of hook data.
- `pointer: number`: An index that increments as hooks are called during render.

Each hook entry typically stores:
0. `HookType`: An enum identifying the hook (for validation).
1. `Value`: The primary value (state, memoized value, etc.).
2. `Metadata`: Secondary data (setter function, dependency array, etc.).

### Pseudo-code Implementation

#### 1. Internal State Management
```javascript
function pushState(fiber, hookType) {
  const {state, pointer} = fiber;
  
  // Validate hook order (standard Rules of Hooks)
  if (state[pointer] !== undefined && state[pointer] !== hookType) {
    throw new Error("Hooks called out of order");
  }
  state[pointer] = hookType;

  const index = pointer;
  fiber.pointer += 3; // Advance to next hook slot
  return index;
}
```

#### 2. `useState` Implementation
```javascript
function useState(initialState) {
  const fiber = getCurrentFiber();
  const i = pushState(fiber, Hook.STATE);
  const {state, host} = fiber;

  // Initialize if first render
  if (state[i + 1] === undefined) {
    const initialValue = (initialState instanceof Function) ? initialState() : initialState;
    
    // Create stable setter
    const setter = (update) => {
      const prev = state[i + 1];
      const next = (update instanceof Function) ? update(prev) : update;
      
      if (prev !== next) {
        state[i + 1] = next;
        bustFiberMemo(fiber); // Mark fiber as dirty
        host.schedule(fiber);  // Queue for re-render
      }
    };

    state[i + 1] = initialValue;
    state[i + 2] = setter;
  }

  return [state[i + 1], state[i + 2]];
}
```

#### 3. `useHooks` (Scoped Scopes)
```javascript
function useHooks(factory, dependencies) {
  const fiber = getCurrentFiber();
  const i = pushState(fiber, Hook.HOOKS);
  
  // useHooks uses its own memoization for the scope
  const scope = useMemo(() => {
    const parentState = fiber.state;
    const parentPointer = fiber.pointer;
    
    try {
      // Swap to a fresh state array for the factory
      fiber.state = state[i + 1] || [];
      fiber.pointer = 0;
      
      return factory();
    } finally {
      // Save the nested state and restore parent
      state[i + 1] = fiber.state;
      fiber.state = parentState;
      fiber.pointer = parentPointer;
    }
  }, dependencies);

  return scope;
}
```

### Reconciliation Lifecycle
1. **Enter Fiber**: Before calling a component function, `fiber.pointer` is reset to 0.
2. **Execute**: The component runs, calling hooks in sequence. Each hook checks `state[pointer]` to retrieve its persisted data.
3. **Exit Fiber**: After execution, `discardState` is called. If the component returned early or branches changed, it cleans up any remaining hooks in the `state` array that weren't visited.
4. **Busting**: When `setState` is called, the fiber's `version` is incremented. During the next reconciliation pass, the engine compares `fiber.version` with `fiber.memo`. If they differ, the component is re-rendered.

## Structural Data Flow (Built-ins)

These are built-in components (not hooks) evaluated during component reconciliation. They allow for structural "upstream" data flow along the component tree using Map-Reduce patterns.

#### `yeet<T>(value?: T, key?: Key): DeferredCall<ArrowFunction>`
Yeets value(s) upstream structurally.
- **Description**: Yields a value structurally upwards through the immediate element hierarchy.
- **Problem solved**: "Upstream" data flow. Enables a child to propagate geometry, bounds, or data upwards. Unlike Capture, **Yeet bubbles**. It forces the reconciler to physically merge arrays at every level of the tree backtrack until it hits an enclosing reduction boundary (like `gather`) to "catch" it.
- **Usage**:
  ```typescript
  return yeet(myLightValue); 
  ```
- **Implementation (Fiber)**: It relies on structural bounds like `gather` or `mapReduce` defined by an immediate parent or ancestor component to physically "catch" the yeeted elements. 

#### `gather<T>(calls?: LiveNode<any>, then?: LiveFunction<(r: T[]) => LiveElement>, fallback?: T[], key?: Key): DeferredCall<ArrowFunction>`
Gather items from a subtree, into a flat array.
- **Description**: Collects `yeet`ed values within its `calls` subtree and passes them as an array `r` to the `then` callback to render.
- **Problem solved**: Accumulating child values into a contiguous array structure across a portion of the render tree.
- **Usage**:
  ```typescript
  return gather(
    <MyComponents />,
    (items) => <Layout items={items} />
  )
  ```
- **Implementation (Reconciler)**: It creates a fiber yeet state object where `gatherFiberValues` is the reduction operator. `gatherFiberValues` recursively flat-maps (`T | T[]`) collected `yeeted.value` values from child fibers into a single flat array. The gathered array is then evaluated against `then`.

#### `multiGather<T>(calls?: LiveNode<any>, then?: LiveFunction<(r: Record<string, T[]>) => LiveElement>, fallback?: Record<string, T[]>, key?: Key): DeferredCall<ArrowFunction>`
Multi-gather items from a subtree, by object key.
- **Description**: Similar to `gather`, but aggregates yeeted records structurally by keyed categories.
- **Problem solved**: Grouping yeeted child structures by categories automatically based on the tree structure.
- **Implementation (Reconciler)**: It relies on `multiGatherFiberValues` which recursively performs a key-wise flat-mapping against `yeeted` record values.

#### `mapReduce<R, T>(calls?: LiveNode<any>, map?: (t: T) => R, reduce?: (a: R, b: R) => R, then?: LiveFunction<(r: R) => LiveElement>, fallback?: R, key?: Key): DeferredCall<ArrowFunction>`
Reduce values from a subtree, using the given `map(...)` and `reduce(...)`.
- **Description**: Generic reducer. Intercepts `yeet(value)` anywhere in `calls` and maps it using `map(value)`, then recursively reduces all mapped values using `reduce(a, b)`. The final result is passed to `then`.
- **Implementation (Reconciler)**: Reconciler establishes a fiber yeet state with a generic `gather` strategy (`reduceFiberValues`). `reduceFiberValues` recursively executes the `reducer(a, b)` operator against sibling / children fiber accumulated `yeeted` states during fiber mounting / updating. 

#### `fence<T>(calls?: LiveNode<any>, then?: LiveFunction<(r: T) => LiveElement>, fallback?: T, key?: Key): DeferredCall<ArrowFunction>`
Fence gathered items from a subtree.
- **Description**: Blocks `yeet` events from bubbling past this subtree and processes them using a `then` callback.

#### `quoteTo<T>(reconciler: LiveReconciler<T>, calls?: LiveNode<any>, key?: Key): DeferredCall<ArrowFunction>`
Quote a subtree and reconcile it into the given reconciler context.
- **Description**: Quotes `calls` dynamically into another component tree namespace tracked by the `LiveReconciler`.

#### `reconcileTo<T>(reconciler: LiveReconciler<T>, calls?: LiveNode<any>, key?: Key): DeferredCall<ArrowFunction>`
Reconcile quoted calls to a separate tree.

#### `unquote(calls?: LiveNode<any>, key?: Key): DeferredCall<ArrowFunction>`
Escape from quote.
- **Description**: Inside a quoted subtree, escape back into the parent reconciler namespace.

#### `signalTo<T>(reconciler: LiveReconciler<T>, key?: Key)`
Signal = quote yeet an empty value.
- **Description**: Short hand equivalent to quote targeting `reconciler` and immediately yeeting empty value.

#### `suspend(key?: Key)`
Yeet a suspend symbol.
- **Description**: Yeets a special `SUSPEND` symbol which will be intercepted by map/reduce gathers up the tree indicating pending or paused reconciliation.
#### `provide<C>(context: LiveContext<C>, value: C, calls?: LiveNode<any>, key?: Key): DeferredCall<ArrowFunction>`
Provide a value for a Live context.
- **Description**: Supplies a value for a specific `LiveContext<C>` which descendent components can access via `useContext(context)`.
- **Problem solved**: Supply a value to the contextual dependency injection registry for child components.
- **Implementation (Reconciler)**: It attaches the context key and provided value directly to the fiber's context registry map, ensuring all descendant fibers can resolve to it while traversing up their context trail.

#### `capture<T, C>(context: LiveCapture<C>, calls?: LiveNode<any>, then?: LiveFunction<(r: T) => LiveElement>, key?: Key): DeferredCall<ArrowFunction>`
Capture values from a Live context.
- **Description**: Defines a specific capture boundary for a generic `LiveCapture<C>` context, collecting all values yielded to it by its subtree via the `useCapture(capture, value)` hook. 
- **Problem solved**: Define a boundary to "catch" and reduce downstream values injected via `useCapture`.
- **Usage**:
  ```typescript
  return capture(MyCapture, <MyComponents />, (dataArray) => <Layout data={dataArray} />);
  ```
- **Implementation (Reconciler)**: It establishes a `LiveContext` registry (using `makeContextState`) acting as a `Map` that maps descendent fibers to their captured values. It generates a reduction function that extracts and predictably sorts this registry. The reduced values are then passed to the `then` callback during fiber continuation.

#### `morph(calls: LiveNode<any>, key?: Key): DeferredCall<ArrowFunction>`
Morph a call to a Live function.
- **Description**: Morphing will change a component's type, without forcibly unmounting its children.
- **Problem solved**: Changing generic wrapper identities without breaking children state. 

#### `detach<F extends ArrowFunction>(call: DeferredCall<F> | DeferredCall<F>[], callback: (render: () => void, fiber: LiveFiber<F>) => void, key?: Key): DeferredCall<ArrowFunction>`
Detach the rendering of a Live subtree.
- **Description**: The callback is invoked with a render function, which it can call repeatedly to render the detached fiber isolated from its main parent reconciliation loop.

#### `fragment(calls: LiveNode<any>, key?: Key): LiveElement`
Holds an array of Live calls to reconcile.

#### `debug(calls: LiveNode<any>, key?: Key): DeferredCall<ArrowFunction>`
Wrap a fragment in a debug node to mark it.
