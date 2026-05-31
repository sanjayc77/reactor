# Reactor Input Architecture: Flutter Gestures Integration Analysis

This document analyzes the feasibility, challenges, and philosophical implications of leveraging Flutter's `RendererBinding` and `GestureBinding` to manage input, hit-testing, and gesture disambiguation within `reactor_ui`.

## 1. The Core Proposition

Currently, Reactor handles input directly from `dart:ui`'s `PlatformDispatcher`, which means we have to manually parse `PointerDataPacket`, calculate hit tests against our custom layout geometries, and write our own gesture recognizers (handling disambiguation between scrolling, tapping, panning, etc.).

The proposition is to **bypass Flutter's Widget framework** completely, but **retain Flutter's Rendering layer** (specifically the `RenderBox` tree). By projecting our `Fiber` nodes into an invisible twin tree of `RenderBoxes`, we get Flutter's advanced gesture arena and hit-testing semantics for free, without having to rebuild them from scratch.

## 2. Architectural Blueprint: The Twin Tree

To achieve this integration while preserving Reactor's Fiber architecture, we must adopt a "Twin Tree" mapping strategy.

### The Root Drawing Node
Reactor handles its own layout and painting via the Reconciler (a single-pass top-down plunge). We would use a single `FiberRootRenderBox` attached to the `RendererBinding.instance.renderView`. This root node:
- Intercepts Flutter's `Canvas`.
- Passes the `Canvas` to our Reconciler's `executeGlobalPaintPass`.
- Is the *only* node that performs actual drawing.

### The Invisible Proxy Nodes
For every interactive `Component` in the Fiber tree (e.g., a Button or a ScrollView), we instantiate a `FiberInputProxy` (a custom `RenderBox`). These proxies:
- Never paint anything (`paint()` is empty).
- Are positioned and sized strictly by the Fiber layout engine (ignoring Flutter's constraint system).
- Implement `hitTestSelf` or `hitTestChildren`.
- Forward `PointerEvent` data back to the originating Fiber.

These proxies must maintain the exact same hierarchical structure as their Fiber counterparts to ensure Flutter's gesture arena can properly disambiguate interactions (e.g., knowing a Button is *inside* a Scrollable container).

## 3. Key Benefits

- **No Reinventing the Wheel**: We avoid the "herculean task" of building a gesture arena, pointer tracker, multi-touch disambiguator, and velocity calculator.
- **Battle-Tested Hit Testing**: Flutter's hit testing automatically handles complex coordinate transformations, scaling, and rotations out of the box.
- **Ecosystem Integration**: A `ReactorWidget` could easily wrap our `FiberRootRenderBox`, allowing our Fiber trees to be seamlessly embedded inside traditional Flutter applications.
- **Accessibility (Semantics)**: By utilizing the Render tree, we gain a direct bridge to Flutter's `SemanticsBinding`, unlocking accessibility features (screen readers) for our custom UI with minimal effort.

## 4. Challenges & "Rough Edges"

### 4.1. Lifecycle Synchronization (Pointer Leaks)
Flutter's `GestureRecognizer` instances are stateful. If our Reconciler unmounts an interactive component while a user is holding down a pointer on it, we must ensure the corresponding `RenderBox` proxy is cleanly detached and its recognizers are disposed. Failure to perfectly sync the Fiber mount/unmount lifecycle with the `RenderBox` insertion/removal will result in immediate memory and pointer leaks.

### 4.2. Tree Reconciliation Overhead
The "Twin Tree" approach introduces a layer of synchronization overhead. Every time the Fiber tree structurally mutates (adds, moves, or removes children), we must replicate that mutation in the proxy `RenderBox` tree using methods like `adoptChild` and `dropChild`. This adds $O(N)$ overhead to interactive node mutations, somewhat diluting our goal of lightweight $O(1)$ operations.

### 4.3. Frame Driver Misalignment (The Philosophical Friction)
Reactor's Reconciler is a passive state machine driven by a priority queue and throttled by a zero-overhead flag check (`wasEmpty && Reconciler.current == null`).

Flutter's rendering pipeline relies heavily on the `PipelineOwner` dirtying mechanism (`markNeedsLayout`, `markNeedsPaint`). To integrate, we must cede control of the frame scheduling to Flutter's `onBeginFrame` and `onDrawFrame`. 
- **The Risk**: When our Reconciler updates a Fiber, we must carefully signal the corresponding proxy RenderBox via `markNeedsPaint()` or `markNeedsLayout()`. If done incorrectly, we might trigger redundant Flutter frame passes or infinite layout loops. 
- **The Solution**: The proxy `RenderBoxes` must act as strict slaves to the Fiber engine, forcing their `size` property to equal the Reconciler's calculated bounds and ignoring incoming Flutter `constraints`.

### 4.4. The Mapping Complexity (Resolved via Parent Search)
Not every Fiber needs a RenderBox proxy. Only structural boundaries (to maintain hierarchy, e.g., ScrollViews) and interactive leafs (e.g., Buttons) need them. 
* **The "Skips" Simplification**: We do not actually need a complex top-down skipping algorithm during reconciliation to construct the twin tree.
* **The Solution**: On mount, any Fiber that requires a proxy simply walks up its ancestor chain to find the nearest ancestor Fiber that possesses an active proxy `RenderBox`. It then mounts its proxy directly into that nearest ancestor's proxy container.
* **Result**: The twin proxy tree automatically and dynamically compresses itself on mount, bypassing any complex skipping logic during tree reconciliation.


## 5. Summary & Recommendation

Leveraging Flutter's Rendering and Gestures layer via an invisible Proxy Render Tree is technically highly feasible and solves the monumental problem of gesture disambiguation.

However, philosophically, it pulls us slightly away from a pure, standalone `dart:ui` engine and tangles us with Flutter's `PipelineOwner` lifecycle. It effectively requires us to build an Element-to-RenderObject mapping layer similar to what Flutter itself does.

**Recommendation**: Proceed with this approach if the goal is robust, production-ready input handling and standard Flutter app interoperability. The cost of maintaining the synchronization layer for the Twin Tree is significantly lower than the cost of maintaining a bespoke, from-scratch Gesture Arena and Hit-Testing subsystem.

## 6. Implementing `FlutterHost`

Yes, it is entirely possible and highly recommended to implement a `FlutterHost` subclass of `Host` to encapsulate this integration. 

In `reactor_ui`, the `Host` class abstracts the platform dispatcher, scheduling, metrics, and low-level input callbacks. A `FlutterHost` would swap out direct engine-level dependency on `ui.PlatformDispatcher` in favor of Flutter's framework-level bindings (`SchedulerBinding`, `GestureBinding`, `RendererBinding`).

### Comparison: `PlatformHost` vs. `FlutterHost`

| Feature | `PlatformHost` (Current) | `FlutterHost` (Proposed) |
| :--- | :--- | :--- |
| **Frame Scheduling** | Calls `ui.PlatformDispatcher.instance.scheduleFrame()` | Calls `SchedulerBinding.instance.ensureVisualUpdate()` or `RendererBinding.instance.pipelineOwner.requestVisualUpdate()` |
| **Frame Callbacks** | Directly binds `PlatformDispatcher.onBeginFrame` and `onDrawFrame` | Hooks into `SchedulerBinding.instance.addPersistentFrameCallback` or delegates to a host `RenderObject`'s repaint pipeline |
| **Input Events** | Binds `PlatformDispatcher.onPointerDataPacket` and performs manual hit-testing | Lets Flutter's `GestureBinding` do the hit-testing. Receives events routed through the proxy `RenderBox` tree's `handleEvent()` |
| **Metrics Changes** | Binds `PlatformDispatcher.onMetricsChanged` | Registers a listener to `WidgetsBinding.instance.addObserver()` / `onMetricsChanged` |

### Architectural Outline of `FlutterHost`
```dart
class FlutterHost extends Host {
  @override
  void scheduleFrame() {
    // Rely on Flutter's scheduler rather than raw engine scheduling
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  @override
  void requestUpdate() {
    // Mark the proxy render tree dirty so the PipelineOwner knows to update it
    scheduleFrame();
  }

  // Instead of listening to onPointerDataPacket, pointer events are received
  // locally within the Proxy RenderBoxes and forwarded to the respective Renderer.
  void dispatchPointerEvent(int viewId, PointerEvent event) {
    final renderer = _renderers[viewId];
    if (renderer != null) {
      // Forward to target fiber handlers
    }
  }
}
```

## 7. Mapping `ui.FlutterView` to `RenderView`

When supporting the existing `render(rootComponent, [ui.FlutterView? view])` developer API while integrating with Flutter's Rendering layer, we need to map the target `ui.FlutterView` (representing the native window) to a corresponding `RenderView` (the root of the Flutter rendering pipeline).

Flutter's framework handles this mapping depending on whether you are running in **Standalone Mode** (completely replacing the widget tree) or **Co-existence Mode** (inside a Flutter Widget tree).

### Scenario A: Standalone Mode (Pure Canvas replacement)
In a standalone application, Flutter's `RendererBinding` manages the mapping between `ui.FlutterView`s and their corresponding `RenderView` roots.
1. When `render(app, view)` is called, we query `RendererBinding.instance.renderViews` (or `RendererBinding.instance.renderView` for the primary view) to find the `RenderView` associated with the target `ui.FlutterView`.
2. We then assign our root component's `FiberRootRenderBox` (and the `ProxyRootRenderBox` container) as the direct child of that `RenderView`.
```dart
// Finding the matching RenderView
final RenderView renderView = RendererBinding.instance.renderViews.firstWhere(
  (rv) => rv.configuration.view == targetFlutterView,
  orElse: () => RendererBinding.instance.renderView, // Fallback to primary
);

// Map our Twin Tree root to the RenderView's child
renderView.child = FiberRootRenderBox(rootFiber);
```

### Scenario B: Co-existence Mode (Embedded in a standard Flutter App)
If you want to render a Reactor component *inside* an existing Flutter Widget tree (e.g., using a `ReactorWidget(child: MyComponent())`), the target isn't a top-level `RenderView` representing the entire screen/window. Instead, the target is a specific layout sub-region.
1. The developer does not call the global `render(app, view)` directly.
2. Instead, they place a `ReactorWidget` in their standard widget tree.
3. The `ReactorWidget` is a `LeafRenderObjectWidget` that creates a `ReactorRenderObject` (a subclass of `RenderBox`).
4. This `ReactorRenderObject` serves as the local root for the Reactor reconciler. The reconciler uses this local box to get size coordinates and forwards paint calls to the local `canvas` provided by the parent widget tree.
5. In this case, `FlutterView` mapping is implicit: the widget tree is already hosted on a `RenderView` associated with the active `FlutterView`. Reactor's layout and hit-testing coordinate systems are relative to the local `ReactorRenderObject`, and coordinate projection is handled automatically by Flutter when traversing down from the root `RenderView` to the local widget.
```
[RendererBinding] -> manages -> [RenderView (maps to FlutterView)]
                                       │
                                [Standard Widget Tree]
                                       │
                                [ReactorWidget] (maps to local ReactorRenderObject)
                                       │
                                       ├── [FiberRootRenderBox] (paints Reactor UI locally)
                                       └── [ProxyRootRenderBox] (manages child interaction twin-tree)
```

## 8. Adjusted Recommendation (With Flexible API Design)

If we treat the Reactor API as fully flexible and not bound to the legacy `Host` or `PlatformHost` constraints, we can design a much more elegant, native integration with Flutter.

### 8.1. Redefining the `Host` Contract and Responsibilities
If we have a clean slate to redesign `Host` to support Flutter rendering and gestures, we can radically simplify its responsibilities. 

By offloading the window lifecycle and input event routing entirely to Flutter's native `RenderObject` pipeline (where they naturally belong), the `Host` class is stripped of engine callbacks like `onBeginFrame`, `onDrawFrame`, `onMetricsChanged`, or `onPointerDataPacket`. It no longer needs to maintain a registry of active renderers.

Instead, the modernized `Host` focuses exclusively on **scheduling updates** and **asset resolution**.

#### The Clean-Slate `Host` Interface
```dart
abstract class Host {
  /// Schedules a frame to run the reconciler and repaint the layout.
  void scheduleFrame();

  /// Loads a static asset by key from the host environment.
  Future<ByteData> loadStaticAsset(String key);

  /// Provides an AssetLoader for this host.
  AssetLoader get assetLoader;

  /// Provides an ImageCache for this host.
  ImageCache get imageCache;
}
```

#### Production implementation (`PlatformHost`)
```dart
class PlatformHost extends Host {
  static final Host instance = PlatformHost();

  @override
  void scheduleFrame() {
    // Schedule a frame via Flutter's scheduler binding
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  @override
  Future<ByteData> loadStaticAsset(String key) {
    // Send a message to Flutter's native asset bundle channel
    return ServicesBinding.instance.defaultBinaryMessenger.send('flutter/assets', ...);
  }

  // assetLoader and imageCache are constructed using the loadStaticAsset pipeline
  ...
}
```

### 8.2. Implementing `MockHost` for Headless Unit Testing
Because `Host` is now simple, our testing environment `MockHost` becomes incredibly easy to maintain and test:

```dart
class MockHost extends Host {
  final Map<String, ByteData> _mockAssets = {};
  bool frameScheduled = false;
  int scheduleFrameCount = 0;

  void registerAssetBytes(String key, ByteData data) {
    _mockAssets[key] = data;
  }

  @override
  void scheduleFrame() {
    frameScheduled = true;
    scheduleFrameCount++;
  }

  @override
  Future<ByteData> loadStaticAsset(String key) async {
    final asset = _mockAssets[key];
    if (asset == null) {
      throw ArgumentError("Asset '$key' not found in MockHost.");
    }
    return asset;
  }

  ...
}
```

#### Mocking Interactions & Hit-Testing in Tests
Since the twin proxy tree is built using standard, lightweight `RenderBox` nodes, **we do not need `Host` to intercept, mock, or route pointer events**. 

Instead, our unit tests can interact with the proxy `RenderBox`es directly to simulate user inputs, completely headlessly:
1. **Initialize the Root Box:** The test initializes a `ReactorRootBox(app)` on a mock size viewport.
2. **Collect Hit Targets:** We perform a manual hit-test using Flutter's `BoxHitTestResult` API at any target coordinates:
   ```dart
   final hitTestResult = BoxHitTestResult();
   final targetOffset = Offset(150, 250); // The simulated tap position
   
   // Walk the twin proxy tree to find target interactive boxes
   rootProxyBox.hitTest(hitTestResult, position: targetOffset);
   ```
3. **Dispatch Events:** We directly invoke `handleEvent` on the matched targets:
   ```dart
   final event = PointerDownEvent(position: targetOffset);
   for (final entry in hitTestResult.path) {
     entry.target.handleEvent(event, entry as BoxHitTestEntry);
   }
   ```
4. This allows us to fully test complex gesture arenas, gestures, and button triggers in a pure Dart test (without booting standard integration test bindings or simulator engines).

### 8.3. Unifying the Entry Point: `ReactorRoot`
With a flexible API, instead of two different ways to run Reactor (one for standalone, one for widgets), we can unify them around a single `ReactorRoot` component and a custom `ReactorRootBox` (`RenderBox`).

1. **The Custom `RenderBox` (`ReactorRootBox`):**
   This box is a subclass of `RenderBox` that encapsulates the Reconciler loop and holds the root of the Twin Proxy tree.
   ```dart
   class ReactorRootBox extends RenderBox {
     final Component app;
     late final Reconciler reconciler;
     
     ReactorRootBox(this.app) {
       reconciler = Reconciler(
         app,
         (_) => markNeedsPaint(), // Trigger frame update when Reconciler is dirty
       );
     }
     
     @override
     void performLayout() {
       size = constraints.biggest;
       // Run Reconciler layout phase and position twin-tree proxies
     }
     
     @override
     void paint(PaintingContext context, Offset offset) {
       // Run Reconciler paint phase and draw on context.canvas
     }
   }
   ```

2. **Standalone Mode:**
   To run a standalone application, we simply instantiate the `ReactorRootBox` and attach it to the window's `RenderView`.
   ```dart
   void render(Component app, [ui.FlutterView? view]) {
     PureRenderBinding.ensureInitialized();
     final renderView = findRenderViewForView(view);
     renderView.child = ReactorRootBox(app);
   }
   ```

3. **Co-existence Mode (Widgets):**
   To run inside a standard Flutter widget tree, we wrap the `ReactorRootBox` in a standard Flutter `LeafRenderObjectWidget`.
   ```dart
   class ReactorWidget extends LeafRenderObjectWidget {
     final Component child;
     const ReactorWidget({required this.child});
     
     @override
     RenderObject createRenderObject(BuildContext context) {
       return ReactorRootBox(child);
     }
     
     @override
     void updateRenderObject(BuildContext context, ReactorRootBox renderObject) {
       renderObject.updateComponent(child);
     }
   }
   ```

### 8.4. Frame Scheduling Alignment
Because React-style reconciliations can mutate the Twin Proxy `RenderBox` tree, running a reconciliation *during* the layout or paint phase of the root box is prohibited by Flutter (mutating the render tree during layout/paint throws assertion errors).
- **The Strategy:** The reconciler must run **before** the layout/paint passes.
- When `Reconciler` triggers a dirty state, the `ReactorRootBox` schedules a task with `SchedulerBinding` to run the reconciliation before the next frame builds.
- **Distinguishing `markNeedsLayout` vs. `markNeedsPaint` (UI-Level Detection):**
  To keep `reactor_core` completely decoupled from layout and interaction requirements, we should avoid introducing layout flags into the core reconciler. Instead, we can compute whether geometry has changed entirely at the `reactor_ui` level by comparing the previous and current `Layout` trees:
  
  1. **Geometry-Only Comparison (`hasGeometryChanged`)**:
     We can define a lightweight recursive helper in `reactor_ui` that checks only layout-affecting properties:
     ```dart
     bool hasGeometryChanged(Layout? a, Layout? b) {
       if (identical(a, b)) return false;
       if (a == null || b == null) return true;
       // Compare physical layout boundaries and transformations
       if (a.size != b.size || a.offset != b.offset || a.transform != b.transform) {
         return true;
       }
       final aChildren = a.children;
       final bChildren = b.children;
       if (aChildren == null && bChildren == null) return false;
       if (aChildren == null || bChildren == null) return true;
       if (aChildren.length != bChildren.length) return true;
       for (int i = 0; i < aChildren.length; i++) {
         if (hasGeometryChanged(aChildren[i], bChildren[i])) return true;
       }
       return false;
     }
     ```
  2. **Determining the Pipeline Invalidation**:
     When the reconciliation finishes and returns the new root `Layout` tree, we compare it against the previous frame's layout tree:
     - **No Change (`newLayout == lastLayout`)**: Both geometry and visual properties are identical. We bypass the frame completely.
     - **Layout Change (`hasGeometryChanged(lastLayout, newLayout)`)**: If this returns `true`, interactive proxy coordinates or structures have changed. We call `markNeedsLayout()` on the `ReactorRootBox` (which triggers twin-tree layout and subsequently paint).
     - **Paint-Only Change**: If `hasGeometryChanged` is `false` but `newLayout != lastLayout` (e.g., a new `Painter` closure was provided, or colors/opacity changed), the boundaries are identical but visuals differ. We call `markNeedsPaint()` on the `ReactorRootBox`, bypassing Flutter's layout pipeline completely.
- This ensures clean separation: Reconciler runs in the "Build" phase, and Flutter's standard engine handles Layout, Paint, and Hit-Testing in the subsequent phases.



