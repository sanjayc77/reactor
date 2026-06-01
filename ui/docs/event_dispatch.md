# Reactive Event Dispatch Design

This document details the architecture and design for the upcoming **Reactive Event Dispatch and Input Handling System** in `reactor_ui`. It leverages Reactor's native spatial reductions (`Gather` and `Capture`) and context propagation to achieve high-performance, declarative, and boilerplate-free interactive rendering.

---

## 1. Core Philosophy: Input as Spatial Data

In traditional UI frameworks, input handling is imperative:
1. The host intercepts raw platform pointer events.
2. The framework performs an imperative DFS traversal down the layout tree to calculate hits.
3. It builds a hit-test path and bubbles/tunnels the event up the path calling mutable callbacks.

In Reactor, **input is treated as spatial data flowing up**, and **interaction states flow back down**. This aligns with our core Live architecture (derived from `use.gpu`).

```mermaid
graph TD
    A[Host Input Event] -->|1. Event Routed| B[View]
    B -->|2. Hit Test logical coord| C[Gathered Interaction Zones]
    C -->|3. Resolve Hit Path| D[Lookup Originating Fibers]
    D -->|4. Dispatch event to latest Component on Fiber| E[Gesture Handler]
    E -->|5. Update state/context| F[O(1) Subscriber Rebuilds]
```

---

## 2. Spatial Capture & Aggregation

Instead of dynamically querying the visual layout tree for hit detection post-reconciliation, components that want input register themselves as interactive zones in the spatial database.

### 2.1 The `InteractionZone` Definition
We define a layout property or metadata class to represent interactive regions:

```dart
class InteractionZone {
  final String id;
  final Rect bounds;
  final PointerEventListener listeners;

  const InteractionZone({
    required this.id,
    required this.bounds,
    required this.listeners,
  });
}
```

### 2.2 Capturing Zones Upwards
Any interactive component (like a `GestureDetector` or `Button`) uses the `useCapture` hook to yield its interactive properties to the nearest boundary:

```dart
class GestureDetector extends Component {
  final Component child;
  final void Function() onTap;

  const GestureDetector({required this.child, required this.onTap});

  @override
  Iterable<Component>? render() {
    // Capture our interactive zone to the nearest parent boundary
    useCapture(interactionContext, InteractionZone(
      id: useFiber().id.toString(),
      bounds: Rect.fromLTWH(0, 0, width, height), // Resolved during layout
      listeners: PointerEventListener(onTap: onTap),
    ));
    
    return [child];
  }
}
```

---

## 3. Nested Interaction Boundaries (`Gather`)

At the root of the view (or at specific layout boundaries like scroll areas), an `InteractionSystem` acts as a `Gather<InteractionZone>` boundary. 

```mermaid
graph TD
    Root[InteractionSystem Gather Boundary]
    Scroll[ScrollContainer Intercept/Gather Boundary]
    Button1[Button Capture]
    Button2[Button Capture]

    Scroll -->|Aggregates & Offset/Clip| Root
    Button1 --> Scroll
    Button2 --> Scroll
```

### 3.1 Scroll & Clip Translation
Intermediate layout nodes (like scrollable panels) can act as intermediate boundaries. They gather the child interactive zones, apply scroll offsets to their bounds, and clip or discard zones that fall outside the viewport before passing the aggregated list further up.

### 3.2 Modal Isolation
Modal overlays can register a high-priority interaction boundary. When active, this boundary intercepts and discards all event captures from components below it, naturally preventing click-throughs without needing complex focus-traversal checks.

---

## 4. Solving the Stale Closure Problem (Active Fiber Event Delegation)

In React-style frameworks, passing inline closures (`onTap={() => doSomething(state)}`) creates a new function reference on every render. If we memoize components by comparing props, we either:
1. Re-render the component because the callback changed (negating memoization).
2. Skip rendering the component, which causes the layout tree to retain the *old* closure reference, leading to **stale closures**.

### The Solution: Active Fiber Lookup
Reactor resolves this elegantly because the reconciler **mutates the component instance on the active fiber in-place** even when a component bails out.

1. **Fiber Linkage**: Every `Layout` node stores a reference to its creating `IFiber`.
2. **Dynamic Lookup**: When a hit is detected on a layout node, the dispatcher retrieves `layout.fiber.component`.
3. **Delegation**: It dynamically calls the event handler from the fresh component instance on the fiber:
   ```dart
   final component = layout.fiber?.component;
   if (component is GestureDetector) {
     component.onTap(); // Always runs the latest closure!
   }
   ```
This design allows developers to safely exclude closures from component `props` lists, achieving optimal reconciliation memoization with zero stale closures.

---

## 5. Declarative Interaction States

For simple interactions (like hovering, focusing, or pressing), we can bypass callback-driven rendering entirely.

1. The `InteractionSystem` maintains the active hover/focus state.
2. It propagates this state down via context.
3. Components subscribe to their active state in $O(1)$ time:
   ```dart
   final isHovered = useHoverState(myId);
   return Box(
     color: isHovered ? ThemeColor.primary : ThemeColor.secondary,
     child: ...,
   );
   ```
Only the components whose active states change will re-render, keeping interaction highly declarative and performant.
