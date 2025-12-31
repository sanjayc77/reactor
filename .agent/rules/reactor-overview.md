---
trigger: always_on
---

# AGENTS.md

## Project Overview
This project is a **React 16-like UI library written in Dart**. It provides a declarative, component-based architecture similar to Flutter Widgets but utilizes a generic, platform-agnostic reconciler.

### Core Philosophy
* **Const Declarative UI:** The UI is composed of immutable `Component` configurations.
* **Platform Agnostic:** The core reconciliation logic is decoupled from the rendering backend (DOM, Canvas, Terminal, etc.).
* **Performance by Reference:** The primary optimization strategy relies on Dart's canonicalized constants. If two component references are equal, no reconciliation is performed for that subtree.

---

## Architecture & Concepts

### 1. The Component
The `Component` is the fundamental building block. It is strictly **immutable** (marked with `@immutable`) and must always have a `const` constructor.

**Definition:**
* **`render()`:** Returns the next layer of the UI tree. Can return `Iterable<Component>?`.
    * Return `null` for leaf nodes.
    * Return `Iterable` (or `List`) for multiple children.
    * Return a single `Component` (which is also an `Iterable`) for one child.

**Agent Constraint:**
* Always define components with `const` constructors.
* Never add mutable state fields to a `Component` class. State must be handled via Hooks.

### 2. The Reconciler & Fibers
* **Fiber:** The internal node used by the reconciliation algorithm to hold state, side-effects, and tree structure.
* **Recursive Step:** The reconciler calls `.render()` recursively until it returns `null` or an `Iterable<Component>`.

**Optimization Rule (CRITICAL):**
The reconciler checks reference equality (`identical(oldComponent, newComponent)`) before processing updates.
* **If true:** The update is skipped entirely (bailout).
* **Implication:** Agents must ensure that props changes result in new instances, while stable props leverage `const` to maintain reference identity.

### 3. Hooks & Side Effects
Side effects (layout, subscriptions, timers) are managed via Hooks, which interact with the `HostInterface`.

* **`HostInterface`:** The bridge to the underlying platform.
* **Lifecycle:** Resources are registered on **mount** and cleaned up on **unmount**.
* **Agent Constraint:** Do not perform side effects inside `render()`. All side effects must be wrapped in `useEffect` or equivalent hook primitives.

### 4. Hook Usage
* **`useState`:** For managing local component state.
* **`useEffect`:** For performing side effects (data fetching, subscriptions). Must return a cleanup function if needed.
* **`useContext`:** For accessing values from the nearest `ContextProvider<T>` ancestor.
* **Rules:** Only call hooks at the top level of `render()`. Do not call them inside loops or conditionals.

### 5. Context & Dependency Injection
* **`ContextProvider<T>`:** A component that injects a value of type `T` into the tree.
* **Purpose:** Allows passing runtime dependencies (like services or themes) through `const` component boundaries without prop drilling.

---

## Coding Standards

### Dart Specifics
* **Version:** Dart 3.x+
* **Style:** Follow standard Linter rules (`pedantic` or `lints`).
* **Constructors:** Prefer `const` constructors for all classes involved in the UI tree.

### Pattern Examples

**Correct Component Definition:**
```dart
class MyButton extends Component {
  final String label;
  final VoidCallback onPressed;

  // MUST be const to allow reference equality checks
  const MyButton({
    required this.label,
    required this.onPressed,
  });

  @override
  Iterable<Component>? render() {
    // Return child structure...
  }
}
```

Correct Usage of Leaf Component:

```dart
@override
Iterable<Component>? render() {
  if (!shouldShow) {
    return null;
  }
  return ChildComponent();
}
```

### Development Workflow

#### Build & Test
Agents should use the following commands to verify work:

- Run Tests: dart test
- Format Code: dart format .
- Analyze: dart analyze

#### Verification Checklist
Before submitting changes, the agent must verify:

- All new Components have const constructors.
- render() methods are pure and free of side effects.
- Tests pass using dart test.
- No mutable fields exist on Component classes.
- Update AGENTS.md if core architectural patterns change.