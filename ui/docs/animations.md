# Reactor Animation Design

## Overview
Reactor Motion is a declarative animation engine designed for high-performance UI and 3D scene graphs. It is architected as a **System-Centric** feature of `reactor_ui`, where the entire animation lifecycle—from timing to orchestration—is encapsulated within a self-contained `AnimationSystem`.

---

## The "Systems" Architecture

Reactor UI is organized into **Systems**, which are modular components that inject specific capabilities into the application root via Context.

### 1. The `AnimationSystem`
The `AnimationSystem` is the root provider for all motion-related features. It manages the persistent state of the animation engine and provides the necessary "connective tissue" to the rest of the tree.

```dart
class AnimationSystem extends Component {
  final Component child;
  const AnimationSystem({required this.child});

  @override
  Iterable<Component>? render() {
    // 1. Initialize the Driver (Timing) and Registry (Memory)
    final driver = useMemo(() => MotionDriver(), []);
    final registry = useMemo(() => MotionRegistry(), []);

    // 2. Provide them to the tree
    return ContextProvider<MotionDriver>(
      value: driver,
      child: ContextProvider<MotionRegistry>(
        value: registry,
        child: child,
      ),
    );
  }
}
```

### 2. The Animation Driver (The Ticker)
The **`MotionDriver`** acts as the heartbeat of the system. It is platform-agnostic and relies on the Host (Renderer) to "tick" the clock.

- **`MotionDriver`**: A stable container that holds the current `Duration` and manages frame listeners.
- **Handshake**: The Host (Renderer) calls `driver.tick(duration)` on every platform frame.

### 3. Spatial Coordination (The Handshake)
The core "magic" of Reactor Motion is the use of **Spatial Reductions** to coordinate animations across the component tree without manual wiring.

- **`Timeline` (Gatherer)**: Acts as a boundary that collects motion intents.
- **`Motion` (Yeeter)**: "Yeets" its presence and target properties up to the nearest `Timeline`.

#### The Handshake Algorithm:
1.  A `Motion` component checks for a `TimelineContext`.
2.  If found, it calls `useCapture(timelineRegistry, this)`.
3.  The `Timeline` boundary (a `Gather<TimelineResult>`) iterates over all captured `Motion` instances during the **Resume** phase (after children are laid out).
4.  It calculates the global schedule and injects animated values back down via a specialized **Sub-Context**.

### 4. O(1) Performance via Context
To avoid re-rendering the entire parent tree on every frame (60fps), `Motion` updates a stable **`Ref`** (called a `MotionValue`). 
- Intermediate components bails out via `const` or `props` reconciliation.
- Only the leaf-level **Transform/Opacity** components that consume the `MotionValue` re-render.

---

## Core Components & Primitives

### 1. The `Motion` Component
The primary declarative entry point. It uses strongly typed properties for common transforms and a `custom` map for user-defined animated values.

```dart
class Motion extends Component {
  final Object? id;
  final Component child;
  
  // Hardcoded type-safe properties for common transforms
  final double? x, y, z;
  final double? opacity;
  final double? scale, scaleX, scaleY;
  final double? rotate, rotateX, rotateY, rotateZ;
  
  // Support for custom animated values (e.g. shader uniforms)
  final Map<String, MotionValue>? custom;
  
  // Target states
  final MotionProps? initial;
  final MotionProps? animate;
  final MotionProps? whileHover;
  final MotionProps? whileInView;
  final MotionProps? exit;

  final Transition? transition;

  const Motion({
    super.key,
    this.id,
    required this.child,
    this.x, this.y, this.z,
    this.opacity,
    this.scale, this.scaleX, this.scaleY,
    this.rotate, this.rotateX, this.rotateY, this.rotateZ,
    this.custom,
    this.initial,
    this.animate,
    this.whileHover,
    this.whileInView,
    this.exit,
    this.transition,
  });
}
```

### 2. `Timeline` & Sequencing
Handles complex choreography inspired by AnimeJS.

```dart
Timeline(
  sequence: (tl) => tl
    .add('box1', x: 100, duration: 500)
    .add('box2', opacity: 1, offset: '-=200'),
  child: Stack(children: [
    Motion(id: 'box1', child: Box1()),
    Motion(id: 'box2', child: Box2()),
  ]),
)
```

### 3. Shared Element Transitions (Magic Motion)
Allows elements to "fly" across different parts of the tree during navigation.

#### `MotionRegistry` (Spatial Memory):
The `MotionRegistry` stores **`MotionSnapshot`** objects. It is scoped to the `AnimationSystem` and persisted across navigation within the same registry context.

```dart
class MotionSnapshot {
  final Rect globalBounds;   // Position/Size in screen space
  final double opacity;      // Inherited opacity
  final DateTime timestamp;
}
```

---

## Capabilities & Use Cases

### Implicit Animations
- **What**: Automatic transitions when props change.
- **Use Case**: Button hover states, tab switching, simple entry/exit.

### Physics-based Motion (Springs)
- **What**: Mass, stiffness, and damping instead of duration and easings.
- **Use Case**: Interactions (dragging, tossing) where items need "weight" and a tactile feel.

### Interactivity (Drag & Scroll)
- **What**: Driving `MotionValue` via external inputs.
- **Use Case**: Parallax backgrounds, pull-to-refresh, custom sliders.

### Viewport Detection (`whileInView`)
- **What**: Triggering animations based on visibility.
- **Use Case**: Editorial scrolling experiences where text/images fade in as they enter the screen.

```dart
Motion(
  initial: const MotionProps(opacity: 0, y: 20),
  whileInView: const MotionProps(opacity: 1, y: 0),
  child: const FadeInContent(),
)
```

---

## Frame Loop & Scheduling

To achieve optimal touch responsiveness and correct spatial collision resolution during animations, Reactor divides the frame lifecycle into two distinct execution phases managed by the platform `Host`:

### 1. `onBeginFrame(Duration duration)` (The Animation Tick)
* **Responsibility**: Advance time for all active animators.
* **Mechanism**: 
  * The Host receives the VSync tick timestamp and calls `MotionDriver.tick(duration)`.
  * The `MotionDriver` iterates through its active tickers, advancing their progress.
  * Tickers update their corresponding `MotionValue` refs and mark their specific consuming fibers dirty.
  * If any tickers remain active (i.e. animation has not settled), the `MotionDriver` notifies the host to schedule the next frame immediately.

### 2. `onDrawFrame()` (The Render Pass)
* **Responsibility**: Topologically reconcile the tree, resolve layout reductions, paint, and render the frame.
* **Mechanism**:
  * The Host runs `reconciler.reconcile()`.
  * The reconciler processes all dirty fibers, including those dirtied by animations (in `onBeginFrame`) and those dirtied by pointer gesture inputs (dispatched in the inter-frame window).
  * The completed layout tree is painted and submitted to the platform graphics compositor via `FlutterView.render`.

---

## Implementation Notes
- **Folder Structure**: All animation code resides in `lib/src/system/animation/`.
- **Interpolation**: Use a robust `Lerp` utility for colors, matrices, and vectors.
- **Spring Solver**: Use a 4th-order Runge-Kutta integrator for stable physics at varying frame rates.
- **Coordinate Translation**: The `Renderer` provides `globalToLocal` and `localToGlobal` helpers by traversing the `Layout` tree.
- **Unit Testing**: Decoupling the `MotionDriver` clock into a Context provider allows headless tests to simulate animations frame-by-frame by manually pumping `driver.tick(duration)` without requiring a real platform graphics/VSync binding.

---

## Rendering Performance: Offsets vs. Transforms & Repaint Boundaries

Unlike standard Flutter, which caches visual layout representations (`RenderObject`s) and utilizes GPU-composited layers (`TransformLayer`, `OffsetLayer`), Reactor currently has a simpler, single-pass pipeline:
1. **Reconciliation & Layout**: The layout tree (composed of [Layout](file:///Users/sanjay/work/dart-projects/reactor/ui/lib/src/builtins.dart#L445) nodes) is rebuilt on reconciliation during `onDrawFrame()`.
2. **Immediate Paint Pass**: The entire layout is traversed recursively and drawn onto a single flat canvas which is compiled into a single `ui.Picture` via [LayoutSystem](file:///Users/sanjay/work/dart-projects/reactor/ui/lib/src/system/layout_system.dart).


This model has major implications for rendering performance during high-frequency animations (e.g., translation, rotation, scale):

### Offsets vs. Transforms
* **Offsets**: In Reactor's current architecture, translating children using offsets is extremely performant because it translates to a simple floating-point offset addition (`accumulatedOffset + layout.offset`) during drawing.
* **Transforms**: Matrix transforms (via the [Transform](file:///Users/sanjay/work/dart-projects/reactor/ui/lib/src/widgets/transform.dart) widget) require canvas stack manipulations: `canvas.save()`, `canvas.translate()`, `canvas.transform()`, and `canvas.restore()`. For flat pictures rebuilt every frame, these canvas-level matrix adjustments are actually *less* performant than coordinate additions.

### The Next Pivot: Repaint Boundaries
To unlock the true high-performance potential of matrix transforms (such as for `Flow` or `Transform` widgets), Reactor requires a way to cache pre-recorded drawings of subtree branches:
* **The Concept**: Introduce a `RepaintBoundary` component that wraps its child.
* **Mechanism**: During the paint pass, if a `RepaintBoundary` is clean:
  * It retrieves its cached `ui.Picture` (or `ui.Image`) recorded during a previous frame.
  * It draws the cached picture directly onto the parent canvas at the new transform/offset coordinates.
* **Benefits**: This completely bypasses the execution of all recursive paint/drawing calls for the child's subtree. The CPU only issues a single draw command for the cached picture/layer, which the GPU renders using hardware-accelerated matrix transforms.

