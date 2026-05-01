# use.gpu vs Classic React: Reconciliation & Performance Architecture

This document details the precise architectural differences between standard React's reconciler and the `use.gpu` reconciler implementation (`@use-gpu/live`), particularly addressing how the `use.gpu` paradigm supports high-performance graphics and computation workloads. This analysis focuses on the structural mechanics of Fibers, the pointer-based Hook state, and the bidirectional traversal model.

## 1. Hook State Management: Array vs. Linked List

### Classic React: Linked Lists
In standard React, the `memoizedState` property of a Fiber holds a linked list of Hook objects. 
*   **Structure:** Each hook call (e.g., `useState`) creates a new object containing the hook's state, a pointer to the `next` hook, and internal queues.
*   **Traversal:** When a component renders, React iterates through this linked list. If `useState` is called, it returns the value of the current hook object and advances the pointer to `next`.
*   **Limitations:** This requires memory allocation (creating an object) for *every* hook call across the tree. Navigating linked lists incurs cache misses, which is a significant penalty in rendering thousands of UI elements or scene graph nodes rapidly.
*   **Rules constraint:** This is why you cannot conditionally call hooks; if you skip a hook in the list during render, the internal pointer is misaligned for the rest of the component execution.

### use.gpu: Flat Array and Pointer Execution
The `@use-gpu/live` architecture fundamentally reorganizes this into a **flat, pointer-based array**. 
*   **Structure:** A `LiveFiber` has a `state` array (a flat list of arbitrary `any` values) and a `pointer` (an integer index). 
*   **State Slots:** Each hook consumes a fixed number of slots (defined by `STATE_SLOTS = 3`).
    *   Slot 0: `HookType` (an Enum value for validation, securing execution order).
    *   Slot 1: `Value` (the state or memoized value).
    *   Slot 2: `Metadata` (e.g., a setter function, dependency array, etc.).
*   **Traversal Pipeline:**
    1.  **Enter Fiber:** Before the component executes, `fiber.pointer` is reset to `0`. 
    2.  **Execute Component:** When `useOne` or `useState` is called, the hook retrieves `state[fiber.pointer]`. After retrieval, the pointer increments: `fiber.pointer += STATE_SLOTS`.
    3.  **Exit Fiber:** Crucially, after internal rendering completes, `discardState(fiber)` is invoked.
*   **Garbage Collection advantage:** The array is pre-allocated or grows. Hook state involves reading primitive indices, averting heavy garbage-collector churn (creating new hook objects pointlessly) which induces unmanageable micro-stuttering in WebGPU animations.

### The "Conditional Hook" Caveat (The Discard Mechanism)
Because the `use.gpu` lifecycle includes a rigorous "Exit" phase invoking `discardState`, it permits a unique behavior: **Hooks theoretically can change conditionally if they are at the end of the tree**.

If a component renders, hits 5 hooks, but on the next frame hits an early `if (return)` after 2 hooks, `fiber.pointer` will be at index 6 (2 hooks * 3). After the function ends, `discardState` begins reading from index 6 to the end of the existing `state` array. It identifies what *was* there, and deterministically executes teardown logic (e.g., resolving `useResource` destructors or unregistering `useCapture` references) that were abandoned. 

## 2. Fiber Traversal Style: DFS Recursion vs. Work Loop

### Classic React: Interruptible Priority Work Loop
React relies on the `ReactFiberWorkLoop`. 
*   **Mechanics:** It constructs the Fiber tree asynchronously. It picks up a "unit of work," processes a fiber, and optionally yields control back to the browser's main thread (using `requestIdleCallback` conceptually or MessageChannels) based on the "Lane" priority. 
*   **Performance Profile:** This provides unparalleled *UI responsiveness*—a heavy render won’t freeze the tab, preventing native button clicks. But this context-switching and priority queueing carries significant overhead. 

### use.gpu: Recursive Slice Traversal
`use.gpu` abandons interruptible work loops for raw speed relying on a synchronous, sliceable DFS traversal (Depth-First Search) found around `renderFiber` and `flushMount`.
*   **`renderFiber(fiber)`**: 
    1.  Calculates whether the fiber is memoized via `version` check against `memo`. If identical, it halts. 
    2.  If invalid, it executes the target `bound` component function. 
    3.  Captures the returned JSX (the `LiveElement`).
*   **`updateFiber(fiber, element)`**: 
    1.  Examines the newly returned `element`.
    2.  Determines type changes (`MORPH`, arrays, specific Built-in reductions). 
    3.  Calls `reconcileFiberCalls(fiber, calls)`.
*   **`reconcileFiberCalls`:** 
    1.  Aligns "old" fibers and "new" requested calls using `key` props.
    2.  Unmounts abandoned children. 
    3.  Pings `updateMount()` to process mounts or updates.
*   **Recursion (`flushMount`):**
    `flushMount` manages the direct recursion. It immediately calls `renderFiber` on the generated children in a synchronous plunge. 
*   **Host Delegation and Stack Protection:** Because synchronous recursion can blow the v8 stack in deep WebGPU scene-graphs, `host.slice(mount.depth)` delegates whether to continue traversing immediately or push the continuation back onto an execution queue internal to the Host. The scheduler delegates entirely outside of Reconciler territory giving the render engine ultimate control.

## 3. Directional Data Flow: Bidirectional (Yeet) vs. Downward

The most important performance feature in the `use.gpu` reconciler is how it avoids global re-renders using tree-based spatial computing patterns.

### Classic React: Lifting State Up
In React, data flows strictly downward via Props and Context. If child component "C" deep in the tree computes a value that parent component "A" needs to know about:
1.  Parent A establishes a `useState` and passes the `set()` setter downward through B, down to C (or via a Provider).
2.  Child C triggers the setter. 
3.  **Result:** Parent A re-renders. Component B re-renders. Component C re-renders. The traversal is triggered from the very top of the branch, demanding heavy optimization with `memo` to avert catastrophic frame drops.

### use.gpu: The Yield / Yeet / Gather reduction
`@use-gpu/live` treats the component tree as an active spatial topology that flows bi-directionally using built-ins `yeet` and `gather`. 
*   **Mechanics of Yielding:**
    *   Child calls `return yeet(myGeometry)`. 
    *   The `updateFiber` checks if the `yeet` value changed. 
    *   If changed, it triggers `bustFiberYeet(fiber)`.
*   **Structural Invocation:** `bustFiberYeet` traverses *upwards* along the internal parent pointers (`yeeted.parent`), invalidating cached `reduced` values until it hits a Fiber that issued a `gather` or `mapReduce` instruction.
*   **Targeted Rendering:** Only the precise root reduction boundary (`visitYeetRoot(quote.to)`) is flagged for a re-visit. The intermediate nodes between the `gather` and the `yeet` are entirely undisturbed and skip reconciliation completely.
*   **Reduction Mechanism (`gatherFiberValues` / `reduceFiberValues`):** When the `gather` root re-evaluates, the system runs a high-speed traversal that maps and reduces the locally yeeted fiber states into a contiguous flat array. No components execute—merely their cached outputs are accumulated structurally.

*Performance Benefit:* You can possess a parent `Scene` that `gather`s 50,000 independent `Light` components. If one `Light` shifts location, only that single `Light` component executes to yield a modified value, and the `Scene`'s specific continuation executes to process exactly the updated 50,000 values. The remaining 49,999 Light components remain entirely asleep, averting the React "lifting state up" bottleneck.

## 4. Resource Allocation (`useResource`)
Graphics contexts mandate instantaneous binding. 

*   **React `useEffect` Penalty:** Standard `useEffect` operates passively. It triggers after the browser repaints. If you use it to instantiate a WebGPU buffer or load a texture, the component has already evaluated. The screen paints blank or fallback state. The effect fires, builds the resource, sets a state, forcing a *second* internal frame to actually submit and draw the texture.
*   **`useResource` immediate execution:** `useResource` acts like a synchronous execution gate during the render cycle. If dependencies vary, the callback invokes, allocates a WebGPU texture or Shader memory immediately, binds the disposal routine, and surfaces the constructed resource *before* the component returns, enabling the current frame to command drawing instructions utilizing it directly. 

## 5. Execution Timing and DOM/Host Mutation

### `discardState` Evaluation Timing
`discardState` evaluates **synchronously during the render phase**, immediately after the functional component returns its JSX, but *before* its children are visited. Because `use.gpu` relies on a pointer-based flat array for Hooks, `discardState` simply iterates from the current `pointer` index to the end of the `state` array, cleaning up whatever was abandoned by an early return or branching condition.

### The Absence of a "Commit" Phase
`use.gpu` **does not have a generic Commit phase**. 
Classic React divides work into a pure "Render" phase (computing the changes without side-effects) and a "Commit" phase (where all `useEffect` invocations and DOM mutations execute globally across the mutated tree). `@use-gpu/live` instead favors immediate execution:
*   Resources bindings (`useResource`) allocate WebGPU buffers and textures synchronously during the render traversal.
*   Data flowing upward (`yeet()`) evaluates and maps immediately as the renderer processes Fiber topological boundaries.

### Handling Topology & Mutations
Because `use.gpu` primarily constructs abstract scene graphs and computation layers rather than a sequential DOM tree, it bypasses the necessity of a batched Commit phase. 

In standard React, batching DOM mutations (`appendChild`, `removeChild`) until the end of the render cycle prevents visual browser tearing. `use.gpu` handles the concept of mutations entirely differently:
1.  **State as Topology:** The element tree itself *is* the data structure. Mutations are expressed by how the tree generates and yields (`yeet`) arrays, not by pushing discrete DOM node updates to an external renderer wrapper.
2.  **Host Delegation (`HostInterface`):** When mutations or state changes *do* surface (e.g., via `useState`), they trigger `host.schedule(fiber)` or `host.visit(fiber)`. The Reconciler itself stays agnostic; it is up to the custom `HostInterface` implementation to batch these notifications and eventually execute a `host.flush()` resolving frame redraws cleanly.

## 6. Tree Structure: No Double Buffering
Classic React employs a **double-buffered Fiber tree** consisting of a "current" tree and a "work-in-progress" (WIP) tree, linked by an `alternate` pointer. React builds the WIP tree asynchronously in the background. Once the render phase completes, the commit phase swaps the WIP tree to become the active tree, guaranteeing that a partially rendered tree is never presented on screen or evaluated partially. 

`@use-gpu/live` does **not** double-buffer the Fiber tree. 
*   **No `alternate` pointer:** The `LiveFiber` data structure exclusively maintains local hierarchy bounds: downward mounts (`mount`, `mounts`, `next`) and upward yield paths (`yeeted.parent`, `quote`). There is no WIP tree proxy.
*   **In-Place Mutation:** During reconciliation (`updateMount`), if a fiber simply receives new props without changing type, its `.args` array and pointers are updated **in-place**.
*   **Why it works:** Because the reconciler abandons the async interruptible work-loop in favor of immediate synchronous DFS recursion, the engine doesn't "pause" mid-render. The reconciliation stack evaluates definitively, allowing the tree to live purely in the present state. The actual visual double buffering mandated by WebGPU rendering architectures is securely handled by the `HostInterface` or native pipelines absorbing the scene structure post-render, externalizing layout stability from the Fiber structure itself.

## Summary for Dart Implementation
To successfully translate this high-performance model to Dart:
1.  **Forego heavy scheduling and objects:** Do not copy the complex Dart/Flutter interruptible schedulers. Lean on an immediate-mode depth-first processing loop for resolution speed.
2.  **Pointer-Array over Linked Lists:** You must back `LiveFiber` with a `List<dynamic>` state array, utilizing an integer slot cursor reset during `enterFiber` to avert object instantiation memory issues overhead during intense 60Hz evaluation cycles. Let the Garbage collector sleep as much as possible.
3.  **Strict Lifecycle Exit Mechanism:** You absolutely need the `discardState` (teardown) iteration executed predictably upon Fiber component exit. This guarantees dangling references in branching condition trees are correctly eliminated. 
4.  **Embrace Structural Reduction Patterns:** Imbuing internal fibers with `yeet` aggregation caches creates tree-bound bidirectional data streams which outclasses callback-prop-drilling rendering taxes.

## 7. Blueprint: Dart Fiber & Reconciler Architecture
To successfully translate the `@use-gpu/live` reconciler to Dart, the implementation must lean on an immediate-mode depth-first processing loop rather than interruptible pacing. It should swap traditional linked lists for pointer-driven Arrays, and enforce a strict teardown `discardState` mechanic on hook components.

Below is the structured architectural skeleton required.

### Contextual Fiber Class Layout
By exploiting Dart's strong object-oriented typing and referential equality (`identical(a, b)` for `const` objects), the Fiber topology can be simplified immensely. We drop the distinction between single `mount` passes and array `mounts`, mapping all tree bounds purely to a single `List<Fiber> children`. `Component` instances carry their own immutable data ("props") yielding drastically simplified memory tracking.

```dart
typedef Key = Object;

abstract class Component {
  final Key? key;
  const Component({this.key});

  /// The component executes its logic and returns its structural layout.
  /// Returning dynamic explicitly allows users to return scalar components or List<Component>.
  dynamic render(); 

  /// Hook for the reconciler to allow components to modify or augment the Downward Context.
  /// By default, it acts as a transparent pass-through.
  ContextState? injectContext(ContextState? parentContext) => parentContext;

  /// Denotes if this component is a boundary that gathers or reduces spatial data.
  bool get isReductionBoundary => false;

  /// Executes AFTER children evaluate (only if [isReductionBoundary] is true). 
  /// Allows boundaries like `<Gather>` to process bubbled yeets and emit a continuation.
  dynamic renderContinuation(YeetState? aggregatedYeets) => null;
}

/// Arbitrary wrapper for a hook's internal state
abstract class HookState {
  void dispose(); // Invoked by exitFiber if the hook is abandoned
}

class Fiber {
  final int id;
  
  // --- Execution Context ---
  Component component;        // The immutable Component blueprint
  
  // --- Evaluation State ---
  bool isDirty = true;        // Flagged by state updates to queue Reconciler passes
  
  // --- Hook State Management ---
  List<HookState> hooks = []; // Flat array of hook states
  int hookIndex = 0;          // The current pointer during execution
  
  // --- Tree Topology ---
  Fiber? parent;              // Upward pathway for bubbling yeet invalidations
  List<Fiber> children = [];  // Simplified! Universal list of all child boundaries
  
  // --- Continuations ---
  // If this fiber is a reducing boundary (like mapReduce or gather), 
  // 'next' points to the continuation fiber that executes AFTER children.
  Fiber? next;                
  
  // --- Spatial Routing (Bidirectional data flow) ---
  YeetState? yeeted;          // Downward-inherited target cache for spatial reductions
  ContextState? context;      // Inherited dependency injections
  
  Fiber({required this.id, required this.component, this.parent});

  // ========== Lifecycle Methods ==========
  
  void enterFiber() {
    hookIndex = 0;
    // Bind to a global context so hooks can grab this fiber
    CurrentFiber.set(this); 
  }

  dynamic executeFiber() {
    // Call the component evaluating the layout representation
    return component.render(); 
  }

  void exitFiber() {
    // Teardown logic! (Equivalent to discardState in JS)
    // If we exited the component early, destroy any hooks we didn't visit.
    if (hookIndex < hooks.length) {
      for (int i = hookIndex; i < hooks.length; i++) {
        hooks[i].dispose();
      }
      hooks.length = hookIndex; // Truncate abandoned hooks
    }
    CurrentFiber.clear();
  }
}
```

### Depth-First Synchronous Reconciler
This illustrates the direct DFS tree walk, utilizing an idiomatic Dart linear scan diffing implementation over the `children` list, natively replacing hash-mapped pointer keys.

```dart
class Reconciler {
  /// Fibers marked as dirty waiting for processing
  final List<Fiber> dirtyQueue = [];
  Fiber? rootFiber;

  /// Pure isolated state queueing. No Host knowledge whatsoever.
  void scheduleUpdate(Fiber fiber) {
    if (!fiber.isDirty) {
       fiber.isDirty = true;
       dirtyQueue.add(fiber);
    }
  }

  /// Sweeps all queued local updates before proceeding
  void flush() {
    while (dirtyQueue.isNotEmpty) {
      final batch = List.of(dirtyQueue);
      dirtyQueue.clear();
      for (var fiber in batch) {
        reconcileFiber(fiber);
      }
    }
  }

  /// The main execution loop invoked by whatever external Host/Engine wraps this implementation.
  /// Returns `true` if cascading side-effects triggered MORE dirty queues mid-render,
  /// signaling to the Host that a subsequent flush boundary is required.
  bool reconcile(Component rootComponent) {
    // 1. Maintain the static memory root organically
    rootFiber ??= Fiber(component: rootComponent);

    // 2. Digest targetted mutations mapped deep within the tree
    flush();

    // 3. Guarantee top-level layout synchronicity (will automatically bail out incredibly fast 
    // if 'rootFiber.isDirty == false' thanks to the check inside reconcileFiber)
    reconcileFiber(rootFiber!);

    // Tell the Host if we require another tick to clear cascading evaluations
    return dirtyQueue.isNotEmpty;
  }
  
  /// The robust Recursive DFS plunge.
  void reconcileFiber(Fiber fiber) {
    // 1. Clean Check (Fast path bailout)
    if (!fiber.isDirty) {
      return; 
    }

    // 2. Execute Component Lifecycle
    fiber.enterFiber();
    dynamic element = fiber.executeFiber(); // Returns Component or List<Component>
    fiber.exitFiber();

    fiber.isDirty = false; // Mark structurally clean post-execution

    // 3. Diff and Align Topology
    // Convert the evaluated result to a normalized list guaranteeing universal array boundaries
    List<Component> newElements = _normalizeToList(element);
    _alignChildren(fiber, newElements);

    // 4. Spatial Routing (Downward / Context & Yeet Caches)
    // Have the component optionally compute a localized context
    final branchContext = fiber.component.injectContext(fiber.context);

    // Yeets flow *downwards* as cache objects. Every child must receive its own UNIQUE
    // YeetState instance so its `.value` and `.reduced` slots do not overwrite its siblings!
    for (var childFiber in fiber.children) {
       childFiber.context = branchContext; // Inherit Parent Dependencies
       childFiber.yeeted = fiber.component.isReductionBoundary 
             ? YeetState(boundaryFiber: fiber, parent: fiber.yeeted)
             : YeetState(parent: fiber.yeeted); 
             
       // Note: The missing link! During `reconcileFiber(childFiber)`, `childFiber.executeFiber()` runs.
       // If the component calls `useYeet(myData)`, the Hook internally does:
       //    CurrentFiber.yeeted.value = myData;
       //    bustFiberYeet(CurrentFiber);

       reconcileFiber(childFiber); 
    }

    // 5. Continuations & Spatial Reductions (The Pull)
    // If the component is a reduction boundary (like `<Gather>`), we invoke a post-children
    // lifecycle pass so it can construct new layouts based on the aggregated yeets.
    if (fiber.component.isReductionBoundary) {
       // We actively pull/gather the yeeted values downward from the sub-tree NOW,
       // rather than constantly bouncing or bubbling arrays during the traversal.
       // This highly efficient pass skips clean sub-trees utilizing `fiber.yeeted.reduced` caches.
       final aggregatedYeets = _gatherFiberValues(fiber);
       
       dynamic continuationLayout = fiber.component.renderContinuation(aggregatedYeets);
       if (continuationLayout != null) {
          // Structurally mount the new layout to the continuation pointer
          fiber.next ??= Fiber(id: generateId(), component: _normalizeToList(continuationLayout).first, parent: fiber);
          //! (A robust implementation would properly diff the continuation branch here)
          fiber.next!.isDirty = true;
       } else if (fiber.next != null) {
         _unmountFiber(fiber.next!);
         fiber.next = null;
       }
    }

    if (fiber.next != null) {
      fiber.next!.context = fiber.context; // Inherit context across continuation
      reconcileFiber(fiber.next!);
    }
  }

  /// Linear Scan Array Diffing & Key Management
  void _alignChildren(Fiber parent, List<Component> newElements) {
    final oldChildren = parent.children;
    final List<Fiber> newChildren = [];
    bool rekeyed = false;
    
    // We attempt an elegant linear scan alignment. 
    // This is computationally faster for typical interface arrays where additions 
    // and removals generally append or maintain basic sequential order.
    
    int oldIndex = 0;
    for (int newIndex = 0; newIndex < newElements.length; newIndex++) {
        final newComponent = newElements[newIndex];
        
        // Fast path: In-place update via referential equality
        if (oldIndex < oldChildren.length) {
            final oldFiber = oldChildren[oldIndex];
            
            // Dart natively supports React-style `memo()` for free! 
            // If the user uses `const` constructors, `==` uses `identical()` which is O(1).
            // If they pass dynamic props, they can override `operator ==` on their Component
            // to specify custom deep prop equality. If equal, the node bails out (memoizes)!
            if (oldFiber.component == newComponent) {
                // Props are equivalent. Bail out of updates!
                newChildren.add(oldFiber);
                oldIndex++;
                continue;
            } else if (oldFiber.component.runtimeType == newComponent.runtimeType && 
                       oldFiber.component.key == newComponent.key) {
                // Component identity updated (new props/data), 
                // but structurally identical. Mutate fiber component pointer in-place!
                oldFiber.component = newComponent;
                
                // IMPORTANT: We must flag this child to re-evaluate its layout 
                // during the recursive traversal because its props have shifted!
                oldFiber.isDirty = true; 
                
                newChildren.add(oldFiber);
                oldIndex++;
                continue;
            }
        }

        // Structural shift occurred (re-ordering, insert, or type changed).
        // A robust implementation searches forward in oldChildren for a matching key here.
        // For brevity: hard-mount a new Fiber if sequence breaks unexpectedly.
        rekeyed = true;
        newChildren.add(Fiber(id: generateId(), component: newComponent, parent: parent));
    }
    
    // Unmount any abandoned trailing children
    while (oldIndex < oldChildren.length) {
        _unmountFiber(oldChildren[oldIndex]);
        oldIndex++;
    }

    parent.children = newChildren;

    if (rekeyed && parent.yeeted != null) {
       // CRUCIAL USE.GPU BEHAVIOR:
       // If the array reordered/shifted, upstream 'gather' arrays must be invalidated!
       bustFiberYeet(parent); 
    }
  }

  /// Traverses upwards to invalidate 'yeeted.reduced' caches and notify 
  /// the nearest reduction boundary (like `<Gather>`) that it must re-evaluate.
  void bustFiberYeet(Fiber fiber) {
    YeetState? currentYeet = fiber.yeeted;
    
    while (currentYeet != null) {
      // Invalidate the cached sub-tree reduction so it is forced to recompute
      currentYeet.reduced = null; 
      
      // If we hit the boundary that originally instantiated this Yeet chain, wake it up!
      if (currentYeet.boundaryFiber != null) {
        scheduleUpdate(currentYeet.boundaryFiber!);
        break; 
      }
      
      currentYeet = currentYeet.parent;
    }
  }

  /// Pull-based gather algorithm utilized by Continuations.
  List<dynamic> _gatherFiberValues(Fiber fiber) {
    final result = <dynamic>[];
    if (fiber.yeeted?.value != null) {
       result.add(fiber.yeeted!.value);
    }
    
    for (var child in fiber.children) {
       // Fast Path: Skip traversing sub-trees that haven't changed!
       if (child.yeeted?.reduced != null) {
           result.addAll(child.yeeted!.reduced);
       } else {
           final childValues = _gatherFiberValues(child);
           child.yeeted?.reduced = childValues; // Cache it!
           result.addAll(childValues);
       }
    }
    return result;
  }

  bool _isReductionBoundary(Fiber fiber) {
    // Determine if this boundary maps or gathers spatial data.
    return fiber.next != null || fiber.component.isReductionBoundary;
  }

  /// Recursively unmounts a fiber subtree. This guarantees all descendant 
  /// hooks abandon GPU resources, subscriptions, and active closures securely.
  void _unmountFiber(Fiber fiber) {
    // 1. Teardown all active hooks definitively (not just trailing ones)
    for (var hook in fiber.hooks) {
      hook.dispose();
    }
    fiber.hooks.clear();

    // 2. Recursively descend to destroy the entire topological sub-tree
    for (var child in fiber.children) {
      _unmountFiber(child);
    }
    fiber.children.clear();

    // 3. Destroy continuations (reduction boundaries like Gather or Providers)
    if (fiber.next != null) {
      _unmountFiber(fiber.next!);
      fiber.next = null;
    }
    
    // 4. Prevent zombie executions if this fiber was pending in the dirtyQueue
    fiber.isDirty = false;
  }
  
  List<Component> _normalizeToList(dynamic element) {
     if (element == null) return [];
     if (element is List) return element.cast<Component>();
     return [element as Component];
  }

  // The missing piece you observed:
  void useYeet(dynamic myData) {
    final currentFiber = CurrentFiber.get();
    
    if (currentFiber.yeeted != null) {
      // 1. Hook inserts directly into the localized downward cache
      currentFiber.yeeted!.value = myData;
      
      // 2. We dynamically bust the cached branches so the `<Gather>` evaluates it on the continuation pull!
      bustFiberYeet(currentFiber);
    }
  }
}
```

## 8. Built-in Operations: Object-Oriented Alternatives to Symbols

In the original `@use-gpu/live` TypeScript implementation, advanced features like `Yeet`, `Provide`, and `Gather` are implemented using special `DeferredCall` objects with internal magic symbols (like `{f: PROVIDE}`). The reconciler explicitly intercepts these symbols via `if/else` ladders.

In the Dart port, we achieve feature parity elegantly through Object-Oriented polymorphism, removing all engine-level hardcoding. The 15+ operations can be distilled into four structural categories:

### 1. Hook-Driven Operations (No Components Required)
*   **`YEET`**: Dart developers use a `useYeet(value)` hook which directly inserts the payload into `CurrentFiber.yeeted` during the normal `render()` phase. No `<Yeet>` wrapper component is required.
*   **`SUSPEND`**: Translates to throwing specialized state structures or standard hooks, rather than relying on abstract Component types.

### 2. Context Injection (`PROVIDE`, `CAPTURE`)
Instead of `PROVIDE` component symbols, Dart relies on the optional `injectContext` override in the base `Component` class.
*   **`PROVIDE`**: A standard `<ContextProvider>` just overrides `injectContext` to merge its payload into the downward topology.
*   **`CAPTURE`**: `<Capture>` instances use `injectContext` to push a mutable Map layout ($O(1)$) down the tree for descendants to safely populate via hooks.

### 3. List Layouts (`FRAGMENT`, `EMPTY`)
Because `Component.render()` returns `dynamic`, it natively supports returning `null` (Empty) and `List<Component>` (Fragments) evaluated cleanly during standard DFS unwrapping.

### 4. Continuations (`GATHER`, `MAP_REDUCE`, `FENCE`)
Executing layout logic **after** children finish evaluating requires formalizing "Continuations".
Dart implements this cleanly by separating the `render()` lifecycle from `renderContinuation()`:
1. Returning `true` for `isReductionBoundary` flags the Reconciler that a continuation is pending.
2. The Reconciler evaluates children recursively, dispensing a new `YeetState` caching target downward into the tree.
3. Once the tree passes back upward, it actively gathers the values utilizing the pull-based `_gatherFiberValues()` logic, and calls `renderContinuation(aggregatedYeets)` on the component to dynamically construct a post-evaluation UI, structuralizing it securely into `fiber.next`.

### 5. Multi-Root Boundaries (`QUOTE`, `UNQUOTE`, `RECONCILE`)
The only exceptions requiring specialized sub-interfaces are those that coordinate distinct Reconciler runtime environments natively (e.g., rendering a nested WebGPU subgraph directly through DOM properties). These require explicitly pausing the current execution loop to fork logic to a nested engine.

## 9. Spatial Routing Dynamics (Context, Yeet, Capture)
`@use-gpu/live` and our Dart blueprint replace standard Prop Drilling with three core mathematical patterns. 

### Context (Downward Flow)
Contexts inherit natively downwards. 
When a parent evaluates a child branch, it bridges `childFiber.context = fiber.context;`. This means descendants naturally possess an `O(1)` hash map structure of dependency-injected data. If a `<Provider>` component is evaluated, it mathematically merges its new payload into its own local `fiber.context` dictionary *before* DFS traversal reaches its children, implicitly shadowing inherited properties recursively across its specific branch.

### Yeets (Downward-Pull Strategy)
Unlike legacy bubbling patterns, `@use-gpu/live` and our Dart architecture employ a **pull-based downward flow** for Yeets. 

Rather than constantly mutating and concatenating arrays natively during the Reconciler diff phase, `YeetState` caches are pushed **downwards** just like Context! When a `<Gather>` runs, it issues a `YeetState` boundary reference that shadows down into children components.

When a deep component evaluates, invoking `useYeet(value)` assigns the value locally to `fiber.yeeted.value` and triggers an invalidation (`bustFiberYeet`). The `bustFiberYeet` merely walks upwards across `yeeted.parent` pointers, clearing the `.reduced` cache property of ancestor branches, and wakes up the targeted `<Gather>` root boundary.

Finally, when the `<Gather>` boundary issues its continuation pass, it executes an actively initiated top-down map traversal algorithm (`_gatherFiberValues`). This meticulously maps the descendant `yeeted.value` properties into a definitive flat array sequence, skipping clean, un-dirtied sub-trees natively utilizing the `.reduced` cache. This ensures structural arrays are allocated *exactly once* during the render cycle, safeguarding deterministic frame drops on aggressive tree topologies.

### Captures (Asynchronous Extraction)
Captures are the performance inverse of Yeets, specifically engineered to bypass array merging delays. 
While Yeets require every single intermediate structural layer to allocate and merge array states upward, a `Capture` natively exploits Context.
1. The `Capture` component allocates a single mutable `Registry Map`.
2. It embeds a reference to this `Map` *downward* directly into its `fiber.context`.
3. When deep, asynchronous, or suspended nodes intend to yield data upwards, they access the `Registry Map` natively from Context and execute immediate $O(1)$ memory insertions (`registry.set(myFiber, payload)`).

This completely circumvents all structural merging operations. It is mathematically ideal for `Suspense` and decoupled closures. However, because $O(1)$ dictionary insertions execute invisibly decoupled from topological iteration, the Capturing boundary is forced to manually execute a topological sequence sorting algorithm across the `Map` keys before rendering the outputs if logical visual order is strictly required!

## 10. Understanding Gather, Continuations, and `Fiber.next`

These three concepts—`Fiber.next`, the dual `render` functions, and the `gather` feature—are intimately connected inside the `use.gpu` spatial architecture. They represent the solution to a major React performance bottleneck: **"Lifting state up."**

### The Problem: Lifting State Up
In standard React, if multiple children deep in the tree compute data (e.g., 50,000 independent `Light` components calculating their positions) and a parent (`Scene`) needs to draw them all at once, you must "lift state up". You pass a `setState` callback down to all 50,000 children. When they update, the parent re-renders, causing the whole branch to re-render, destroying rendering performance.

`use.gpu` solves this by treating the UI tree as a spatial data stream using **"Yeet"** (yielding data) and **"Gather"** (collecting data). 

### The Two-Pass Lifecycle (Why Two `render()` Functions?)
To make Gather/Yeet work, a component like `<Gather>` actually needs to execute at *two different times* during the reconciler's depth-first traversal. 

1. **`render()` (First pass - The Setup):** The component renders its natural children. These children evaluate and compute their work.
2. **`renderContinuation(...)` (Second pass - The Payoff):** This executes **AFTER** all the children and sub-components have evaluated. It takes all the values the children threw ("yeeted") upwards, and uses that aggregated array to build a *new* UI layout.

Because standard React reconcilers evaluate a component once and then move to its children forever, Dart/use.gpu uses a **Continuation** mechanic to allow components to pause, evaluate children, and resume.

### What does `Fiber.next` do?
`Fiber.next` is where the Reconciler mounts the layout produced by the second pass (`renderContinuation`).

Think of standard topology:
* `Fiber.children`: Points to the sub-tree going *downward*. 
* `Fiber.next`: Points *forward* in time. 

Once the reconciler finishes processing the entire `Fiber.children` subtree, it checks if `Fiber.next` exists. If it does, it inherits the context and continues traversing down that sequence. It allows a single component to essentially branch time: "First compute my children, then process my `next` continuation branch."

### How the `gather` feature actually flows (The "Pull" Strategy)
The lifecycle of spatial aggregation is resolved performantly through a sequence of operations:

1. **The Downward Shadow:** When the `<Gather>` component renders, the Reconciler pushes a `YeetState` cache object *downward* into the tree (similar to React Context). 
2. **The Yeet:** Deep in the tree, child components execute. If they call `useYeet(myData)`, the data is injected directly into their localized downward cache slot. The child then sends a signal `bustFiberYeet()` *upward* to tell the `<Gather>` boundary "I have new data!". **Crucially, the intermediate ancestor components between the Yeet and the Gather NEVER re-render.**
3. **The Pull:** Instead of constantly merging arrays as data bubbles up (which is slow), `<Gather>` waits. Once the Reconciler finishes the children phase, `<Gather>` triggers `_gatherFiberValues()`. This acts like a vacuum, sweeping extremely fast down the tree sequentially to "pull" the `myData` elements into a flat array. It instantly skips clean sub-trees because of `.reduced` caching. 
4. **The Continuation:** The flat array of aggregated data (e.g., 50,000 spatial light positions) is passed directly into `renderContinuation(aggregatedYeets)`. `<Gather>` returns its completed layout, which the Reconciler attaches to `Fiber.next` and renders to the screen without disturbing the React-like state of the rest of the application.

## 11. Context Dependency & Long-Range Invalidation

While `yeet`/`gather` handles upward spatial data flow, `use.gpu` manages downward context updates through a specialized long-range dependency tracking system. This system allows context updates to **instantly bypass memoized intermediate nodes**, which is a significant performance leap over standard React's top-down "discovery" model.

### 1. Data Integrity: Shared Reference Objects
In `use.gpu`, the `values` map in each Fiber does not store the raw context value. Instead, it stores a **Mutable Reference Object** (e.g., `{ current: value }`).

*   **Shallow Inheritance**: When a Fiber is created, it inherits its parent's context map via a shallow copy. 
*   **Shared References**: Because the copy is shallow, every fiber in a sub-tree (until shadowed by another provider) holds a pointer to the **exact same reference object**.
*   **Instant Propagation**: When a Provider's value changes, it updates `ref.current = newValue`. This change is immediately visible to every fiber in the sub-tree concurrently, even those that are currently memoized or deep in a dormant branch.

### 2. Subscription: Targeted Registration (`useContext`)
When a component calls `useContext(context)`, it establishes a formal long-term link:
*   **Root Lookup**: The hook retrieves the `root` (the ID of the provider fiber) from the fiber's `context.roots` map.
*   **Host Registration**: It calls `host.depend(fiber, root)`. This registers the consuming fiber as a long-range dependent of the provider ID in the **Host's global dependency table**.
*   **Cleanup**: A cleanup task is tracked (`host.undepend`) to sever the link if the consumer unmounts.

### 3. Triggering: Jumping the Gap (`bustFiberDeps`)
When a Provider detects a value change (`value !== lastValue`), it doesn't trigger a recursive crawl. Instead:
1.  **Trace Down**: It calls `bustFiberDeps(fiber)`, which asks the Host to find all direct subscribers (`host.traceDown`).
2.  **Marking Dirty**: For every subscriber found (even those 100 layers deep beneath memoized parents):
    *   **`host.visit(sub)`**: Inserts the consumer fiber directly into the Host's priority update queue.
    *   **`bustFiberMemo(sub)`**: Increments the consumer's `version`.

### 4. Out-of-Order Execution
Because the consumer fibers are added to the dirty queue directly, the Reconciler will pop and re-render them individually. The intermediate "memoized" nodes are **completely ignored**.

*   Standard React must shallow-compare props for every intermediate node to "discover" consumers.
*   `use.gpu` jumps straight to the consumer, which reads the already-updated `ref.current` from its context map.

### 5. Solving the Stale Topology Problem
A common bug in reconcilers is "Stale Topology"—where a new provider is inserted above a memoized subtree, but the subtree continues using a stale context map pointing to an older provider. 

`use.gpu` avoids this by linking Context maps to **Fiber Identity**:
1.  **Structural Integrity**: Providers in `use.gpu` are built-in components (`<PROVIDE />`). Inserting a new provider is a **structural change** (e.g., from `A -> B` to `A -> NewProvider -> B`).
2.  **Forced Remount**: When `updateMount` sees a type change (e.g., child is now `NewProvider`), it unmounts the old subtree and mounts the new one. The new fiber instance for `B` is created via `makeFiber`, which adopts the fresh context map from its new parent (`NewProvider`).
3.  **The `morph` Guard**: The optimization that allows in-place type changes (`morph`) has an explicit check: `if (mount.context === fiber.context)`. It will refuse to morph a fiber across a context boundary, forcing a remount if the environment maps have diverged.

## 12. Update Queue Priority & Re-render Cancellation

When multiple fibers are marked dirty simultaneously (e.g., through context updates), the reconciler must ensure they are processed in an efficient order and that redundant work is avoided.

### 1. Depth-First Priority Queue (`makeFiberQueue`)
The `Host` manages dirty nodes using a specialized `FiberQueue`. Unlike a standard first-in-first-out (FIFO) queue, this is a **priority queue sorted by DFS (Depth-First Search) tree order**:
*   **Sorted Insertion**: When `host.visit(fiber)` is called, the queue uses `compareFibers` to find the fiber's exact position in the tree topology.
*   **Root-First Processing**: The scheduler loop always calls `host.pop()`, which returns the fiber closest to the root first. This ensures that parent updates are always processed before their children.

### 2. Automatic Re-render Cancellation (`unvisit`)
A potential conflict arises if a Parent and its Child are both in the dirty queue. If the Parent renders first, its reconciliation logic will naturally reach the Child and render it.

`use.gpu` solves this elegantly via the `unvisit` mechanism:
*   Inside `renderFiber(fiber)`, the first operation is `host.unvisit(fiber)`.
*   If a parent re-renders and reaches a dirty child, the child is rendered as part of that parent's synchronous DFS walk. 
*   That child then immediately removes itself from the Host's global update queue via `unvisit`.
*   This ensures that when the scheduler's main loop eventually reaches the spot where that child was scheduled, it finds the task has already been completed and cancelled.

### 3. The "Caught Up" Check (`version` vs `memo`)
Even in complex cases where a node might remain in the queue, `use.gpu` prevents redundant execution through a versioning check:
*   **`version`**: Incremented whenever a fiber is marked dirty (via `bustFiberMemo`).
*   **`memo`**: The version recorded during the last successful render.

During `renderFiber`, if the reconciler sees that `fiber.version === fiber.memo`, it knows the fiber has already been "caught up" by a parent or a separate update path and immediately bails out.

## 13. Fiber Topology Encoding: Path & Keys

To perform sorted insertions in the update queue, the reconciler must be able to compare the relative positions of any two fibers in the tree at $O(\log N)$ speed. Because Fiber IDs are simple incrementing counters, they do not reflect the tree's topology. Instead, `use.gpu` encodes a fiber's "topological address" using two properties: `path` and `keys`.

### 1. The Path Array (`Key[]`)
The `path` property is a primitive array representing the sequence of sibling identifiers from the root to the current fiber.
*   **Unkeyed Siblings**: Are assigned their integer index in the child array (`0, 1, 2...`).
*   **Keyed Siblings**: Use their user-provided `key` (which can be a string or any other primitive).

### 2. The Keys Metadata (`(number | Map<Key, number>)[]`)
A problem arises when using string keys: `ai < bi` for strings ("user-123" vs "user-456") reflects lexicographical order, not the actual UI order. `use.gpu` solves this by carrying a "lookup metadata" array.

When a fiber is created for a keyed child, it captures its parent's **current sibling lookup map**. 
*   **Structure**: This metadata array stores pairs of `[depth_index, parent_lookup_map]`.
*   **Map Content**: Validates `Key -> Integer Index` according to the parent's current `order` array.

### 3. The Comparison Algorithm (`compareFibers`)
To compare Fiber A and Fiber B:
1.  **Common Ancestor Walk**: The reconciler iterates through both `path` arrays simultaneously until the keys diverge.
2.  **Key Translation**: At the point of divergence, it checks the `keys` metadata for that specific depth.
3.  **Topological Comparison**: 
    *   If a lookup map exists for that depth, it translates the keys (e.g., `"my-key"` and `"other-key"`) into their current integer indices (e.g., `5` vs `2`). 
    *   It then compares the integers: `2 < 5`.
4.  **Result**: If $B < A$, then Fiber B is topologically "higher" or "earlier" in the DFS tree walk and should be processed first.

### why this is robust
By encoding the address as a relative path and utilizing the parent's lookup map for translation, the topology remains correct even if:
*   Fibers are re-ordered or re-keyed.
*   Entire sub-trees are moved.
*   Fibers are instantiated at drastically different times (IDs would be far apart, but paths stay relative).

## 14. Optimizing Topology: Parent Pointers & Dart Implementation

While the `path` array approach is robust, it consumes $O(N \times \text{Depth})$ memory because every fiber holds a copy (or slice) of its lineage. In massive trees, this can be optimized to $O(N)$ memory by using a **Parent Pointer** approach, where fibers only store their local key and a reference to their parent.

### 1. The Parent Pointer Strategy
In this model, each fiber contains:
*   `Fiber? parent`: Reference to the parent fiber.
*   `dynamic key`: The local key (int index or string).
*   `int depth`: Pre-calculated depth to facilitate fast alignment.

Topological comparison then becomes a "lowest common ancestor" (LCA) search followed by a sibling comparison.

### 2. Dart Implementation: Sorted Update Queue
Below is a memory-efficient Dart implementation of the `compareFibers` algorithm and a sorted insertion queue using parent pointers.

```dart
class Fiber {
  final int id;
  final int depth;
  final Fiber? parent;
  final dynamic key;
  
  // The parent's lookup map (Key -> Index) 
  // Required to resolve sibling order for non-numeric keys.
  Map<dynamic, int>? get siblingLookup => parent?.lookup;
  Map<dynamic, int>? lookup; // Local lookup for children

  Fiber({
    required this.id, 
    required this.depth, 
    this.parent, 
    this.key,
  });
}

/// Comparison algorithm for DFS tree order utilizing Parent Pointers
int compareFibers(Fiber a, Fiber b) {
  if (identical(a, b)) return 0;

  // 1. Align depths to find the common horizontal plane
  Fiber curA = a;
  Fiber curB = b;
  while (curA.depth > curB.depth) curA = curA.parent!;
  while (curB.depth > curA.depth) curB = curB.parent!;

  // 2. If one node was an ancestor of the other, the higher depth was the "child"
  if (identical(curA, curB)) {
    return a.depth < b.depth ? -1 : 1;
  }

  // 3. Walk both up in lock-step until they are siblings (sharing a parent)
  while (!identical(curA.parent, curB.parent)) {
    curA = curA.parent!;
    curB = curB.parent!;
  }

  // 4. Compare the two siblings using the parent's topological order
  final parent = curA.parent!;
  final lookup = parent.lookup;
  
  // If parent.lookup exists, use the stored key-to-index mapping.
  // Otherwise, fallback to the primitive key (assumed to be an integer index).
  final indexA = lookup?[curA.key] ?? (curA.key as int);
  final indexB = lookup?[curB.key] ?? (curB.key as int);

  return indexA.compareTo(indexB);
}

/// A priority queue that maintains Fibers in DFS tree order
class FiberUpdateQueue {
  final List<Fiber> _list = [];

  void insert(Fiber fiber) {
    // Avoid duplicates
    if (_list.contains(fiber)) return;

    // Binary search to find the correct topological insertion point (O(log N))
    int min = 0;
    int max = _list.length;
    while (min < max) {
      int mid = min + ((max - min) >> 1);
      if (compareFibers(_list[mid], fiber) < 0) {
        min = mid + 1;
      } else {
        max = mid;
      }
    }
    _list.insert(min, fiber);
  }

  Fiber? pop() => _list.isNotEmpty ? _list.removeAt(0) : null;
}
```

### 3. Comparison of Approaches
| Feature | Path Array (Original) | Parent Pointer (Optimized) |
| :--- | :--- | :--- |
| **Memory** | $O(N \times \text{Depth})$ | $O(N)$ |
| **Comparison Time** | $O(\text{Depth})$ | $O(\text{Depth})$ |
| **Instantiation Time** | Slow (Array Copy) | Fast (Pointer Assign) |
| **Complexity** | Simple | Requires Depth Alignment |

By adopting the Parent Pointer model, the Dart port achieves significant memory savings and faster fiber instantiation while maintaining the same $O(\log N)$ update-queue performance.
