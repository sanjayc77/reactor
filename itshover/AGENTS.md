# itshover Transpiler: Agent Documentation & Troubleshooting

Welcome, Antigravity AI agent. This directory contains a Node.js-based transpiler workspace designed to compile standard TSX-based animated icons from the `itshover` library into clean, statically-typed JSON configurations for the `reactor_ui` vector rendering and animation engines.

## 1. Core Architecture: Dynamic Spying
Instead of statically parsing JavaScript control flow (which contains loops, dynamic delay equations, and complex React state triggers), this transpiler uses a **dynamic analysis (spying) approach**:

*   **Mock React & JSX Runtimes**: We mock React hooks and JSX runtimes inside [lib/mock-react.ts](file:///Users/sanjay/work/dart-projects/reactor/tools/itshover/lib/mock-react.ts) and [lib/mock-jsx.ts](file:///Users/sanjay/work/dart-projects/reactor/tools/itshover/lib/mock-jsx.ts) to intercept component rendering. When Node runs the JSX file, it returns a clean JSON tree of the SVG.
*   **Unique Stable ID Assignment**: At startup, we traverse the SVG element tree and assign a sequential, type-based ID (e.g. `path_0`, `circle_1`, `rect_0`) to every visual vector node. This ensures that element identifiers are 100% stable and consistent across both start and stop animations.
*   **Mock Framer Motion**: We mock `motion/react` inside [lib/mock-motion.ts](file:///Users/sanjay/work/dart-projects/reactor/tools/itshover/lib/mock-motion.ts). The `useAnimate` hook records all `animate(selector, values, options)` calls synchronously.
*   **Virtual Clocks**: To handle async delays (`setTimeout`) and loops (`while` loops driving blinking states), the runner overrides Node's global timers and runs a virtual clock that immediately schedules and runs callbacks, capturing the exact sequence of animations.

---

## 2. Problem Contours & Extension Guidelines

If the transpiler fails on a new or updated icon, follow these guidelines to adapt the tooling:

### Case A: Unsupported CSS Selector
Framer Motion animations target elements using CSS selectors. We support:
*   Class name selectors (e.g. `.peel`, `.banana`).
*   Pseudo-class index selectors (e.g. `path:nth-of-type(N)`).
*   Attribute prefix selectors (e.g. `[class^='p-in']`).
*   Root selector references (`scope.current`, `svg`).

**To extend selector support:**
Update the `findElementsBySelector` helper function inside [bin/transpile.ts](file:///Users/sanjay/work/dart-projects/reactor/tools/itshover/bin/transpile.ts) to support the new pattern.

### Case B: Unsupported Animation Property or Option
If a new icon animates a property that is not mapped (e.g. `skewX`), the JSON output will include it in the `properties` block. Ensure that the Dart side is extended to support rendering this property in the future.

### Case C: Math.random or Non-Deterministic Timing
Some icons (like `brand-twitch-icon`) use `Math.random` to trigger glitches or calculate delays.
*   **Rule**: We override `Math.random()` in `bin/transpile.ts` to return `1.0` during transpilation. This forces all optional/random branches to execute predictably, ensuring stable generated configurations.

---

## 3. The Self-Healing Loop

When you encounter an icon compilation failure during updates:

1.  Run the verification script to identify the failing file:
    ```bash
    ./scripts/self-heal.sh
    ```
2.  If it fails, inspect the error message and open the corresponding TSX file inside the `.opensrc/repos` folder.
3.  Locate the unsupported Framer Motion API or React syntax in the file.
4.  Modify `lib/mock-*.ts` or `bin/transpile.ts` to support the syntax.
5.  Re-run `./scripts/self-heal.sh` until all 180+ icons compile successfully.
6.  Commit the transpiler fix using a descriptive git message (e.g. `itshover: support times option in trophy icon transpile`).
