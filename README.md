# Reactor

A reactive engine for Dart, modeled after the **use.gpu "Live"** architecture. It provides a declarative, component-based system designed for high-performance UIs and 3D scene graphs.

Special thanks to **Steve Wittens** for his inspiring work on [use.gpu](https://gitlab.com/unconed/use.gpu), which serves as the architectural model and inspiration for Reactor's design.

> [!WARNING]
> # 🚧 UNDER CONSTRUCTION 🚧
> This project is currently under active development. Comprehensive documentation, API references, and guides will be provided at a later stage.

---

## Architecture & Core Philosophy

Reactor implements a platform-agnostic declarative component model designed for high-frequency updates (e.g., 60fps animations and interactive scene graphs):

1. **Bi-directional Data Flow:** Supports downward prop/context propagation and upward spatial reductions (Gather/Yeet/Capture).
2. **O(1) Context Propagation:** Storing context values in stable `Ref` objects notifies only the subscribing fibers in $O(1)$ time, skipping intermediate layout node builds completely.
3. **Topological Reconciliation:** Employs a single-pass, in-place reconciler using a priority queue (sorted by fiber depth) to process updates in the correct topological order, preventing double-rendering.
4. **Native Memoization:** Leverages Dart's `const` constructors for $O(1)$ reference bails, and Record-based properties for automatic value-based reconciliation.

---

## Project Structure (Subprojects)

Reactor is structured as a monorepo containing several specialized subprojects:

* **[Reactor Core](./core/)**: The core passive reconciler engine, Fiber tree management, and state/effect hooks.
* **[Reactor UI](./ui/)**: UI systems, rendering layers, gestures, event dispatch, and layout trees.
* **[Reactor DOM](./dom/)**: DOM-specific bindings for web-based rendering.
* **[Reactor SVG](./svg/)**: Declarative SVG layout and rendering components.
* **[Reactor Text](./text/)**: Core typography, layout placement, Knuth-Plass global justification, and rich text rendering.
* **[Reactor Devtools](./devtool/)**: Inspecting and debugging tools for the fiber tree.

---

## License

This project is open-source and licensed under the **MIT License**. See the [LICENSE.md](LICENSE.md) file for details.
