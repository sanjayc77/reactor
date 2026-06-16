# Reactor itshover Transpiler

This folder contains a Node.js-based transpilation tool that converts the TSX/Framer Motion animated icons from the open-source [**itshover**](https://www.itshover.com/) library into a structured, language-agnostic JSON schema. 

The generated JSON files in the `output/` directory are subsequently used by Reactor UI to generate static Dart source code for high-performance, reactive, and zero-runtime-overhead animated SVG icons (WIP).

---

## 💖 Credits & Attributions

We are incredibly grateful to the original creators of the **itshover** library for their excellent design work and creative SVG animation sequences.

- **Official Website:** [https://www.itshover.com/](https://www.itshover.com/)
- **GitHub Repository:** [https://github.com/itshover/itshover](https://github.com/itshover/itshover)

---

## 🚀 How It Works

Instead of trying to parse complex, compiler-optimized TypeScript/JSX ASTs or handle varied control-flow patterns statically, this transpiler uses a **runtime execution interceptor**:

1. **Virtual DOM Mocking:** Mocks basic React elements (`mock-react`) and Framer Motion components (`mock-motion`).
2. **SVG Tree Interception:** Resolves custom SVG structures (`mock-jsx`) into an abstract shape tree containing coordinates, paths, stroke parameters, and group hierarchies.
3. **Animation Sniffing:** Executes hook-based animation logic in a virtual time container using mocked controls (`useAnimation`), capturing exact CSS selector bindings, transition durations, delays, and repeat counts.
4. **Selector Alignment:** Maps selector classes directly to stable sequential indexes of target elements to resolve start vs. stop timeline discrepancies.
5. **Deduplication:** Analyzes sequences of animation frames to collapse repeating patterns into a single step with a `"repeat": "Infinity"` configuration.
