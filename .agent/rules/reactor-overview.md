---
trigger: always_on
---

# Reactor Architecture

## Project Overview
Reactor is a **reactive engine for Dart**, modeled after the **use.gpu "Live"** architecture. It provides a declarative, component-based system designed for high-performance UI and 3D scene graphs.

### Core Philosophy
* **Bi-directional Data Flow:** Supports downward prop/context propagation and upward spatial reductions (Gather/Yeet/Capture).
* **O(1) Context Propagation:** Uses stable `Ref` objects for context. Updating a context value notifies consumers directly in O(1) time without re-rendering the whole tree.
* **Topological Reconciliation:** Employs a single-pass reconciler using a priority queue (sorted by fiber depth) to ensure updates happen in the correct topological order.
* **Native Memoization:** Leverages Dart's `const` constructors and `Record`-based property reconciliation for high-performance bails.

---

## Architecture & Concepts

### 1. The Component & Props
Components are immutable blueprints. To enable "React-style" prop reconciliation, components can override the `props` getter to return a **Dart 3 Record**.

**Optimization Rules:**
* **Reference Bailout:** If `oldComponent == newComponent`, the reconciler skips the subtree.
* **Const Path:** Using `const` constructors results in `identical()` references, which is the fastest path ($O(1)$).
* **Prop Path:** If non-const, overriding `get props => (field1, field2)` allows the reconciler to perform value-based comparison of all fields in one pass.

### 2. The Reconciler (Passive Engine)
The `Reconciler` is a passive state machine. It does not own a loop; it requests to be run by the **Host** via a callback.

* **`render(root, onNeedUpdate)`:** Entry point. Returns a `Reconciler` instance.
* **`reconcile()`**: Processes the dirty queue and executes renders/effects. Returns `void`.
* **`needsReconcile`**: A boolean getter that indicates if there are still dirty fibers in the queue.

* **Topological Sort:** The `_dirtyQueue` is a `SplayTreeSet` sorted by fiber depth. This prevents "double-rendering" when a parent and child are marked dirty in the same cycle.

### 3. Spatial Reductions (Upward Flow)
Reactor supports "Spatial Reductions," where data flows **up** from leaf nodes to specific boundaries.

* **`Gather<T>`:** A boundary that intercepts values "yeeted" by descendants.
* **`Yeet<T>`:** A component that yields a value upwards to the nearest `Gather` ancestor.
* **`Capture<T>`:** A "Keyed Gather." Descendants use `useCapture(context, value)` to push data to a specific boundary identified by a `Context` key.
* **`Resume` (Continuation):** Reduction boundaries automatically manage a `fiber.next` continuation. This allows the boundary to re-render its result *after* its children have completed their pass.

### 4. Context & Refs
Context is optimized for high-frequency updates (e.g. 60fps animations).

* **`useContext(context)`:** Subscribes the current fiber to a context value.
* **`ContextProvider` / `fiber.provide()`:** Injects or updates a context value.
* **Stable Refs:** Context values are stored in `Ref` objects. When a value changes, only the specific fibers that called `useContext` are marked dirty.

---

## Coding Standards

### Performance & Memoization
* **Primary Strategy: Const Components**. Always prioritize using `const` constructors for Components. This leverages Dart's canonicalized constants for instant $O(1)$ reference equality checks during reconciliation.
* **Secondary Strategy: Prop Reconciliation**. If a component cannot be `const`, override the `get props` accessor to return a Record of its fields. This enables value-based reconciliation.

### Pattern Examples

**Prop Reconciliation (Dart 3 Records):**
```dart
class MyComponent extends Component {
  final String label;
  final int value;

  const MyComponent({required this.label, required this.value});

  // Enable automatic value-based reconciliation for non-const instances
  @override
  get props => (label, value); 

  @override
  Iterable<Component>? render() => Text(label);
}
```

**Spatial Capture (Upward Flow):**
```dart
class Light extends Component {
  final Color color;
  const Light(this.color);

  @override
  Iterable<Component>? render() {
    // Yield this light up to the nearest LightCapture boundary
    useCapture(lightContext, this);
    return null;
  }
}
```

### Verification Checklist
Before submitting changes, the agent must verify:
- [ ] Components use `Record? get props` for memoization if they have fields.
- [ ] `hashCode` and `operator ==` on `Component` correctly handle `props`.
- [ ] `Reconciler.needsReconcile` is checked by the host to determine if further passes are required.
- [ ] Spatial boundaries (`Gather`, `Capture`) correctly manage their `fiber.next` continuations.
- [ ] Context updates correctly shadow parent providers by forking the `FiberContext` only when necessary.

---

## Key Differences from Standard React
*   **No Double Buffering**: Reactor reconciles in-place on the fiber tree using topological ordering.
*   **Spatial Logic**: Unlike React (which is strictly downward), Reactor uses `Gather`/`Capture` for complex spatial scene graphs (lights, collision zones, etc.).
*   **Immediate Context**: Context updates are $O(1)$ and don't require re-rendering the intermediate components.

---

## Alignment with Flutter's Threading & Frame Model

### 1. Synchronous Frame Execution
Unlike React on the Web (which utilizes asynchronous, interruptible rendering to keep the browser thread responsive), **Flutter's pipeline is entirely synchronous**. Once a frame tick begins, Flutter synchronously executes its build, layout, and paint passes to submit a new Layer Tree to the rasterizer before the VSync deadline. 

Reactor aligns with this architecture perfectly:
* **Synchronous Frame Resolution**: The flat, iterative loop inside `Reconciler.reconcile()` processes all dirty fibers in a single synchronous pass during `onBeginFrame`.
* **Zero Stack Overhead**: The iterative loop avoids deep recursive stack frame buildup, executing with native Dart performance.

### 2. High-Performance Throttling & Batching
Reactor implements automated, zero-overhead batching of state updates:
* **Dirty-Queue Throttling**: When state updates occur outside of a rendering frame, the host's `onNeedUpdate()` callback is triggered **only** on the transition from 0 to 1 dirty items (`wasEmpty && Reconciler.current == null`). This automatically groups consecutive updates in the same event loop tick into a single frame request.
* **In-Frame Update Absorption**: Any state updates triggered *during* the active reconciliation loop (e.g., inside effects) bypass host scheduling completely. Instead, they are pushed directly into the queue and resolved synchronously in the same frame tick.

### 3. O(1) Context Rebuilds vs. Flutter InheritedWidgets
In standard Flutter, updating a context value via `InheritedWidget` forces the entire subtree below the provider to rebuild. Reactor radically improves on this:
* **Direct Notifications**: Storing context values in stable `Ref` objects notifies only the subscribing fibers in $O(1)$ time, skipping intermediate layout node builds completely.

---

## Current project status
At the start of each session, read project/KI.md to orient yourself to ensure smooth continuation and next steps.

## DOs and DONTs

### 1. DO NOT COMMIT UNILATERALLY
Do not git commit or amend until my explicit say so.

### 2. DO NOT ADD FLUTTER DEPENDENCIES
We are building a flutter framework alternative using dart:ui. As such we cannot import any flutter dependencies in reactor_ui or reactor_core. Unless it is needed in testing infrastructure or a `dev_dependency`. Always check with me before proceeding.

### 3. DO use reactive logic when implementing any feature where it makes sense. `reactor_core` is a tight, high performance and small library that exposes Component and hooks API that allow for reactive style in place of imperative style. It provides an API for efficient spatial routing of data flow across the topology of it's Fiber tree. If it does not make sense to use reactive logic, explain your reasoning always.

### 4. PREFER an implementation plan before making changes. Unless directed by me.

### 5. DO critique my ideas, questions, suggestions or directions for soundness, completeness, engineering tradeoffs, better design and overall direction. ALWAYS strive to improve on the state of the art and one-upping my improvements wherever possible.

### 6. DO use Dart sealed class and pattern matching wherever it makes sense.

### 7. DO interview me on clarity of requirements when designing new Features. But DO NOT limit yourselves to just my input, always offer ways to round off the feature such that they fit the bigger picture of how reactor would be used.

### 8. ALWAYS break the implementation plan in steps that build on previous steps in a dependency order such that each step can be easily implemented in a typical session.