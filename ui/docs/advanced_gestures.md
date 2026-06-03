# Reactor Advanced Gestures & Interactions Architecture

This document describes the prioritization, dependency mapping, and design specifications for high-level gestures and multi-touch capabilities within the Reactor UI framework (`reactor_ui`).

---

## 1. Prioritization & Dependency Order

To build a robust, conflict-free interaction system, the implementation must proceed in a structured sequence where each tier builds upon the foundational mechanics of the previous phase.

```mermaid
graph TD
    A[Phase 1: Gesture Disambiguation / Arena] --> B[Phase 2: Long Press]
    A --> C[Phase 2: Basic Pan / Drag]
    C --> D[Phase 3: Flick / Swipe]
    C --> E[Phase 3: Scroll Viewport Drag]
    C --> F[Phase 4: Multi-Touch Scale / Rotate]
```

### Phase 1: Gesture Disambiguation (The Arena)
* **Description**: A gesture arbitration system (Gesture Arena) where different gesture recognizers register interest in an active pointer sequence and compete to win control (e.g. based on touch-slop thresholds, timeouts, and boundary conditions).
* **Dependency**: None. It is the absolute core system component.
* **Why**: Without it, multi-touch or complex single-touch gestures will conflict. For example, scrolling a viewport vs. dragging a child slider vs. tapping a button would trigger simultaneously on the same pointer down/move sequence.

### Phase 2: Simple Single-Touch Gestures (Long Press & Basic Pan)
* **Description**: Recognizers that operate on a single pointer sequence.
  * **Long Press**: A timer-based recognizer. If a pointer remains down for $N$ ms without moving past a "touch slop" threshold, it wins the arena and triggers.
  * **Basic Pan (Drag)**: Tracks pointer movement. Once the pointer moves beyond the touch slop threshold, it declares victory in the arena and fires drag events.
* **Dependency**: Phase 1 (Arena).

### Phase 3: Flick & Scroll Viewport Drag
* **Description**: 
  * **Flick / Swipe**: Extends the Pan recognizer by recording a rolling window of recent movement events with timestamps. On pointer release (`up`), it calculates velocity to determine if a flick occurred and at what speed.
  * **Scroll Viewport Drag**: Leverages Pan/Flick to update a viewport scroll offset. Discrete scroll (e.g. mouse wheel) bypasses the arena and fires instantly.
* **Dependency**: Phase 2 (Basic Pan / Velocity Tracking).

### Phase 4: Multi-Touch Gestures (Scale, Zoom, Rotate)
* **Description**: Recognizers that track multiple concurrent pointers.
  * Tracks and coordinates multiple active pointer IDs.
  * Calculates the centroid (midpoint), relative distance delta (scale factor), and angular delta (rotation angle) between pointer sequences.
* **Dependency**: Phase 1 (Arena) and Phase 2 (tracking multiple pointer IDs).

---

## 2. Public API Design

In React-style frameworks, we can expose gestures in two main ways: **Component-based wrappers** (classic React/Flutter style) and **Hook-based compositions** (modern React/JS style). 

Here is how both APIs look in Reactor.

### 2.1 Hook-Based Gesture Composition (Recommended)
Hooks are highly composable. They allow a single component to participate in multiple gestures (e.g., pan and zoom) without nesting multiple levels of wrapper components in the render output.

#### Hook Definitions
```dart
// Details for a Pan/Drag gesture
class PanUpdateDetails {
  final ui.Offset delta;
  final ui.Offset localPosition;
  final ui.Offset globalPosition;
  PanUpdateDetails({required this.delta, required this.localPosition, required this.globalPosition});
}

// Details for a Pinch/Scale/Rotate gesture
class ScaleUpdateDetails {
  final double scaleDelta;
  final double rotationDelta; // in radians
  final ui.Offset focalPoint;
  ScaleUpdateDetails({required this.scaleDelta, required this.rotationDelta, required this.focalPoint});
}
```

#### Usage Example: Composing Pan and Pinch Hooks
```dart
class InteractiveViewer extends Component {
  final Component child;

  const InteractiveViewer({super.key, required this.child});

  @override
  Iterable<Component>? render() {
    final offset = useState(ui.Offset.zero);
    final scale = useState(1.0);
    final rotation = useState(0.0);

    // Hook: Pan/Drag
    final pan = usePanGesture(
      onPanUpdate: (details) {
        offset.value += details.delta;
      },
    );

    // Hook: Multi-Touch Scale & Rotate
    final scaleRotate = useScaleGesture(
      onScaleUpdate: (details) {
        scale.value *= details.scaleDelta;
        rotation.value += details.rotationDelta;
      },
    );

    // Hook: Long Press
    final longPress = useLongPressGesture(
      onLongPress: () {
        print("Long pressed!");
      },
    );

    return [
      GestureDetector(
        // We hook up callbacks. The hooks return functions that coordinate internally.
        onPointerDown: (e) {
          pan.onPointerDown(e);
          scaleRotate.onPointerDown(e);
          longPress.onPointerDown(e);
        },
        onPointerMove: (e) {
          pan.onPointerMove(e);
          scaleRotate.onPointerMove(e);
          longPress.onPointerMove(e);
        },
        onPointerUp: (e) {
          pan.onPointerUp(e);
          scaleRotate.onPointerUp(e);
          longPress.onPointerUp(e);
        },
        child: Transform(
          transform: Matrix4.identity()
            ..translate(offset.value.dx, offset.value.dy)
            ..rotateZ(rotation.value)
            ..scale(scale.value),
          child: child,
        ),
      ),
    ];
  }
}
```

---

### 2.2 Component-Based Wrappers (Declarative Wrappers)
If a clean component tree with clear semantic wrappers is preferred, dedicated components can wrap the gesture logic:

```dart
class DragTarget extends Component {
  final void Function(PanUpdateDetails) onDrag;
  final Component child;

  const DragTarget({super.key, required this.onDrag, required this.child});

  @override
  Iterable<Component>? render() {
    final pan = usePanGesture(onPanUpdate: onDrag);
    return [
      GestureDetector(
        onPointerDown: pan.onPointerDown,
        onPointerMove: pan.onPointerMove,
        onPointerUp: pan.onPointerUp,
        child: child,
      ),
    ];
  }
}
```

Using components in a tree:
```dart
class CanvasObject extends Component {
  @override
  Iterable<Component>? render() {
    return [
      PinchZoom(
        onScale: (scale) => print("Scale is $scale"),
        child: DragTarget(
          onDrag: (details) => print("Dragged by ${details.delta}"),
          child: LongPressTarget(
            onLongPress: () => print("Context menu!"),
            child: ColoredBox(color: Colors.red, child: Text("Interact with me")),
          ),
        ),
      ),
    ];
  }
}
```

### Recommendation
Build the **Hook-based API** first (`usePanGesture`, `useScaleGesture`, `useLongPressGesture`) since it represents the core gesture logic. Once the hooks are defined, creating wrapper components is trivial.
