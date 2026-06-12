# Reactor Core

[![Pub Version](https://img.shields.io/pub/v/reactor_core)](https://pub.dev/packages/reactor_core)
[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

**Reactor Core** is the platform-agnostic, high-performance reactive UI and reconciliation engine for Dart. Inspired by the "Live" architecture of `use.gpu`, it introduces a synchronous, single-pass topological reconciler that manages component composition, hook lifecycle states, O(1) context propagation, and bidirectional spatial data flows.

Unlike web-based React, Reactor is engineered for high-frequency game loop ticks, 3D scene graph trees, and synchronous application frames.

---

## Features

* **Synchronous Frame Resolution**: In-place topological reconciliation avoids deep recursion and tail call overhead, executing in a single pass to meet strict vsync/rendering frame budgets.
* **O(1) Context Propagation**: Subscriptions are tracked directly on subscribing fibers via stable `Ref` objects, enabling updates to skip intermediate parent layouts completely and notify listeners in $O(1)$ time.
* **Bidirectional Spatial Flows**: Out-of-the-box support for spatial reductions (`Gather`, `Yeet`, `Capture`) to route and accumulate descendant node configurations (e.g. lighting, physics bounds) bottom-up without lifting state up.
* **Positional Hooks API**: Simple, expressive state and lifecycle primitives (`useState`, `useReducer`, `useEffect`, `useMemo`, `useCallback`, `useResource`, `useRef`).
* **Zero Host/UI Hardcoding**: Pure Dart library with no dependencies on Flutter, `dart:ui`, or any specific canvas/renderer.

---

## Installation

Add `reactor_core` to your `pubspec.yaml`:

```yaml
dependencies:
  reactor_core: ^0.1.0
```

Then, run:

```bash
dart pub get
```

---

## Core Primitives

### 1. Components
Components are immutable blueprints of the UI tree. To enable optimal bailout checks during reconciliation, implement the `props` getter to return a Dart 3 Record of the component's properties:

```dart
import 'package:reactor_core/reactor_core.dart';

class Greeting extends Component {
  final String name;
  final String title;

  const Greeting({required this.name, required this.title});

  // Overriding props allows value-based reconciliation bailout
  @override
  Record get props => (name, title);

  @override
  Iterable<Component>? render() {
    return Text('Hello, $title $name!');
  }
}
```

### 2. Hooks & State
Positional hooks must only be called inside the `render()` method of a component.

```dart
class Counter extends Component {
  const Counter();

  @override
  Iterable<Component>? render() {
    // 1. Declare state
    final (count, setCount) = useState<int>(0);

    // 2. Schedule side-effects (cleanup callback run on update or unmount)
    useEffect(() {
      print('Counter mounted or updated: $count');
      return () => print('Cleaning up counter state: $count');
    }, [count]);

    return Button(
      onPressed: () => setCount(count + 1),
      child: Text('Count: $count'),
    );
  }
}
```

### 3. Context & Refs
Context allows injecting values down the subtree without manual prop-drilling.

```dart
final themeContext = createContext<ThemeData>(ThemeData.light());

class ThemeProvider extends Component {
  final ThemeData theme;
  final Component child;

  const ThemeProvider({required this.theme, required this.child});

  @override
  Iterable<Component>? render() {
    // Provide the theme value down the tree
    return ContextProvider<ThemeData>(
      context: themeContext,
      value: theme,
      child: child,
    );
  }
}

class ThemedText extends Component {
  const ThemedText();

  @override
  Iterable<Component>? render() {
    // Subscribe to context. Only this component rebuilds if theme changes.
    final theme = useContext(themeContext);
    return Text('Hello Theme', style: theme.textStyle);
  }
}
```

### 4. Spatial Reductions (Gather / Yeet)
Spatial reductions let leaf nodes yeet values upwards to the nearest boundary. The boundary then aggregates these values and executes a continuation (`then`) to layout or process children with the reduced data.

```dart
final lightContext = createContext<Map<Fiber, PointLight>>({});

class Light extends Component {
  final Color color;
  const Light(this.color);

  @override
  Iterable<Component>? render() {
    // Yield (yeet) this light's settings upward
    useCapture(lightContext, this);
    return null;
  }
}

class Scene extends Component {
  const Scene();

  @override
  Iterable<Component>? render() {
    // Intercept yeeted lights, and render a SceneView with the collected lights list
    return Capture<PointLight>(
      context: lightContext,
      children: [
        const Light(Colors.red),
        const Light(Colors.blue),
      ],
      then: (List<PointLight> lights) {
        return SceneView(lights: lights);
      },
    );
  }
}
```

---

## Running the Engine

The simplest way to mount and run your application component tree is using the `reconcile` function:

```dart
void main() {
  reconcile(const App());
}
```

For advanced use cases (like animation frame loops or custom host pacing where you want manual scheduling control), you can pass a custom update callback to `reconcile`:

```dart
void main() {
  reconcile(
    const App(),
    (reconciler) {
      // Custom host update scheduling (e.g. requestAnimationFrame)
      reconciler.reconcile();
    },
  );
}
```

---

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
