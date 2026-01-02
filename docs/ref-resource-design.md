# Design Document: useRef and useResource in Dart

This document outlines the design and implementation of `useRef` and `useResource` hooks for the `reactor` reconciliation library. These hooks provide a way to manage imperative lifecycles and stable mutable state within functional components.

## 1. useRef: Stable Mutable Storage

In a functional component, variables are redeclared on every render. `useRef` provides a "box" that persists for the lifetime of the component (fiber) without triggering re-renders when its content changes.

### Core Concept
- **Stable Identity**: The `Ref` object itself never changes.
- **Mutable Content**: The `.value` (or `.current`) property can be updated anytime.
- **Non-Reactive**: Changing the ref's value does not schedule a new render.

### Dart Implementation
```dart
class Ref<T> {
  T value;
  Ref(this.value);
}

/// Returns a stable Ref that persists across renders.
Ref<T> useRef<T>(T initialValue) {
  // Implementation uses the same primitive as 'useMemo'
  // but with an empty dependency list so it only initializes once.
  return useMemo(() => Ref(initialValue), []);
}
```

### Example Usage
Tracking "delta time" between frames without using `useState`:
```dart
Widget MyComponent(Props props) {
  final lastTimeRef = useRef(DateTime.now());

  useEffect(() {
    final now = DateTime.now();
    final delta = now.difference(lastTimeRef.value);
    print("Time since last render: $delta");
    
    lastTimeRef.value = now; // Update ref for next render
  });

  return Text("Hello");
}
```

---

## 2. useResource: Managed Lifecycle

`useResource` is used for objects that require manual cleanup (e.g., `StreamSubscription`, `Timer`, `Worker`). Unlike `useEffect`, it returns the resource **synchronously** during the render phase.

### Core Concept
- **Synchronous Allocation**: The resource is available immediately for the component to use or pass down.
- **Auto-Cleanup**: When dependencies change or the component unmounts, the previous resource is disposed of.
- **Disposer Pattern**: The hook provides a callback to register a cleanup function.

### Dart Implementation
```dart
typedef Cleanup = void Function();
typedef RegisterCleanup = void Function(Cleanup cleanup);

/// Creates a resource and registers a cleanup handler.
T useResource<T>(T Function(RegisterCleanup onDispose) create, [List<Object?>? keys]) {
  // Underlying fiber logic (simplified):
  // 1. Check if keys changed.
  // 2. If changed, call the previous cleanup function.
  // 3. Call 'create' with a wrapper that stores the new cleanup.
  // 4. Return T.
}
```

### Example Usage
Subscribing to a stream:
```dart
T useStreamValue<T>(Stream<T> stream, T initial) {
  final state = useState(initial);

  useResource((onDispose) {
    final subscription = stream.listen((val) => state.set(val));
    onDispose(() => subscription.cancel());
    return subscription;
  }, [stream]);

  return state.value;
}
```

---

## 3. Synergy: useRef + useResource

The combination of these hooks solves the "Stale Closure" problem and manages complex async loops.

### Pattern: The Stable Handler
When you have a long-lived resource (like a global mouse listener) that needs to call a callback passed from props, you don't want to re-subscribe every time the callback changes.

```dart
Widget GlobalListener({required void Function() onClick}) {
  // 1. Keep the latest callback in a Ref
  final clickRef = useRef(onClick);
  clickRef.value = onClick;

  // 2. Subscribe once
  useResource((onDispose) {
    final sub = window.onClick.listen((_) {
      // 3. Always call the LATEST version from the Ref
      clickRef.value();
    });
    onDispose(() => sub.cancel());
  }, []); // Empty keys = single subscription for component lifetime

  return Container();
}
```

### Pattern: The Managed Controller
For complex controllers that have their own internal state and async loops (like a custom Animation Controller):

```dart
class AnimationController {
  double value = 0;
  bool running = false;
  void start() { ... }
  void stop() { ... }
}

Widget AnimatedBox() {
  // Ref keeps the controller identity stable
  final controller = useMemo(() => AnimationController(), []);

  // Resource manages the start/stop life cycle
  useResource((onDispose) {
    controller.start();
    onDispose(() => controller.stop());
    return null;
  }, []);

  return Box(value: controller.value);
}
```

## Summary Comparison

| Goal | useMemo | useRef | useResource |
| :--- | :--- | :--- | :--- |
| **Persistence** | Yes | Yes | Yes |
| **Triggers Render?** | No | No | No |
| **Cleanup?** | No | No | **Yes** |
| **Best For** | Computed values | Mutation/Identity | imperative APIs |
