# Technical Design Document: itshover Transpiler Compiler

This document describes the technical architecture and design of the `itshover` TSX-to-JSON animated icon transpiler. It is written for both human engineers and AI agents in future sessions to ensure a complete understanding of the codebase and its extension paths.

---

## 1. Architectural Philosophy: Dynamic Spying

Traditional compilers parse source files into an Abstract Syntax Tree (AST) to translate syntax. However, the icons in the `itshover` library are written in React and contain a wide variety of JavaScript logic, dynamic variables, closures, loops, and math operations. For example:
*   `MapPinIcon` uses an asynchronous `while` loop that calls `await animate()`.
*   `QrcodeIcon` uses index-based inline functions to calculate staggered delays (`delay: (i) => i * 0.1`).
*   `TrophyIcon` uses custom timeline frame ratios (`times: [0, 0.4, 0.7, 1]`).

Instead of building a complex, fragile JavaScript AST interpreter to translate these logic flows, this transpiler utilizes **Dynamic Spying**:

```mermaid
graph TD
    A[Input TSX Icon] --> B[Node.js Runtime]
    C[Mock React] --> B
    D[Mock JSX Runtime] --> B
    E[Mock motion/react] --> B
    B --> F[Execute render]
    F --> G[Extract JSX SVG tree]
    G --> H[Assign Stable IDs]
    H --> I[Run startAnimation & stopAnimation]
    I --> J[Capture animate calls via Spy]
    J --> K[Deduplicate & Collapse loops]
    K --> L[Generate output/name-icon.json]
```

By loading and executing the TSX file directly in Node.js, we let V8 resolve the JavaScript control flows natively. Our mock dependencies spy on the output, recording the final evaluated shapes and animation commands.

---

## 2. Mocking System & Runtime Interception

Module interception is established in [bin/transpile.ts](file:///Users/sanjay/work/dart-projects/reactor/tools/itshover/bin/transpile.ts) by overriding Node's internal `Module.prototype.require` hook. This ensures that any `import` or `require` of React/Framer Motion resolves to our mock modules located in `lib/`:

### A. React Mock ([lib/mock-react.ts](file:///Users/sanjay/work/dart-projects/reactor/tools/itshover/lib/mock-react.ts))
*   **React Hooks**: Mocks standard hook hooks (`useState`, `useCallback`, `useMemo`, `useRef`, `useImperativeHandle`).
*   **useId**: Emulates React's unique layout/clip identifier using a module-level counter, returning sequential unique strings (`use-id-0`, `use-id-1`, etc.).
*   **createElement**: Maps classic JSX calls `React.createElement(type, props, ...children)` into a unified JSX structure by wrapping children into `props.children` and passing it to the JSX runtime.

### B. JSX Runtime Mock ([lib/mock-jsx.ts](file:///Users/sanjay/work/dart-projects/reactor/tools/itshover/lib/mock-jsx.ts))
*   **Element Capture**: Intercepts JSX element creation (`jsx`, `jsxs`, `jsxDEV`) and returns a flat JSON node tree of the rendered vector graphic.
*   **Normalizations**: Filters out metadata wrapper tags (like `title` or `div`) and normalizes geometric shapes (converting `line`, `polyline`, and `polygon` into paths using standard coordinate mappings).

### C. Motion Mock ([lib/mock-motion.ts](file:///Users/sanjay/work/dart-projects/reactor/tools/itshover/lib/mock-motion.ts))
*   **motion Proxy**: Implements `motion` as a Proxy object. This makes `<motion.path>` evaluate to the string `"path"` in JSX runtime calls, avoiding any special library parsing.
*   **useAnimate / animate**: The `animate(selector, values, options)` function is a spy. When called:
    1.  It appends an `AnimationRecord` to a global `activeAnimations` log.
    2.  It calculates the animation's total duration (`duration + delay`).
    3.  It returns a Promise that resolves using a **virtual setTimeout timer**. This allows async/await animation loops in the icon source code to suspend and yield correctly in virtual time, avoiding execution stalls or memory leaks.

---

## 3. Element ID Stabilization Strategy

To resolve the target of an animation (e.g. knowing that the stop animation for `.terminal` applies to the circle elements from the start animation), we traverse the SVG element tree and assign a **stable unique ID** (e.g. `path_0`, `circle_1`, `rect_0`) to every visual vector node before running the animations.

During the animation recording phase:
1.  When `animate(selector, values, options)` is called, we query the SVG tree for elements matching the CSS selector.
2.  We support class names (`.peel`), indexes (`path:nth-of-type(N)`), attribute prefixes (`[class^='p-in']`), and root scopes (`svg`).
3.  We evaluate the delay function (if stagger is used, like `(i) => i * 0.1`) over each matched element's index.
4.  We output a step for each matched element, using its stable unique ID (e.g. `circle_0`) as the `target`.

This guarantees that element references are 100% consistent between the `elements` tree and the `animations` timeline regardless of how the author structured their CSS selectors.

---

## 4. Loop Pattern Collapsing (Deduplication)

Icons that loop using JavaScript (`while (isAnimatingRef.current)`) will continue to schedule animations during the virtual clock run. To prevent bloated outputs, we run a **deduplication compiler pass** over the captured steps:

1.  **Strict Identical Check**: If all captured steps are identical, we collapse them into a single step flagged with `"repeat": "Infinity"`.
2.  **Pattern tiling**: We search for the smallest repeating pattern sequence of steps that tiles the captured steps (e.g. `[A, B, A, B, A, B]` -> pattern `[A, B]`). If found, we collapse the list of steps to the pattern cycle and mark each step with `"repeat": "Infinity"`.

---

## 5. Fail-Fast Compilation Principle

To prevent silent errors or broken icons at runtime, the compiler operates on a **fail-fast** model:
*   If an icon references an unmapped CSS selector pattern or an unknown SVG shape type, the transpiler immediately throws a fatal exception and halts compilation.
*   This forces developer alignment and makes extending the transpiler safe, as successful compilation guarantees a complete and correct JSON schema.

---

## 6. Rationale: Compiling Programmable Logic to Static JSON

A core design concern is whether translating dynamic, code-driven JavaScript/Framer Motion animations into a static JSON representation loses "runtime intelligence" (such as state checking, sequencing, and control flow). 

The transpilation model succeeds here because of the specific, highly structured nature of animated UI icons:

### A. The Binary Interaction State Model
All `itshover` icons respond to a single binary input: **is the user hovering or not?**
Rather than having complex branching states (like routing or data-dependent views), the icon is a state machine transitioning between two primary states: `idle` and `hovered`.
*   **Hover Start (`onMouseEnter`):** Executes a transition timeline (`start` sequence).
*   **Hover End (`onMouseLeave`):** Executes a reset timeline (`stop` sequence).

By dynamically executing the JS code in our virtual clock environment during both triggers, we capture the exact final outcome of these transitions, collapsing the javascript branching logic into two linear execution manifests.

### B. Preserving Code Constructs in Data
The transpiler maps JavaScript logic directly into declarative JSON primitives without losing visual behavior:
*   **Sequential Animations (awaited code):** An async sequence of `await animate(...)` calls maps to sequential items in the JSON steps array. The Dart runtime executes these steps in order, waiting for the transition duration of the previous step to complete.
*   **Concurrent Animations (non-awaited code):** Simultaneous calls to `animate()` are grouped into a single JSON step that applies multiple transform properties concurrently.
*   **Loops & Cycles:** Infinite `while (isHovered)` loops are intercepted by the fake timer clock, identified by the loop pattern collapser, and output as a single step with a `"repeat": "Infinity"` flag. The Dart animation controller will run this in a continuous loop.
*   **Staggers:** Dynamic stagger callbacks (e.g. `(i) => i * 0.1`) are evaluated at transpile-time over the static SVG elements, generating concrete, pre-computed `delay` values in milliseconds in the JSON. This eliminates costly math calculations at runtime.

By executing the code at compilation time, we resolve the JS hooks, timer loops, and React overhead, extracting the raw, optimized vector animation sheet.

---

## 7. Verification & Testing Strategy

To guarantee that the compiled Dart icons are visually and behaviorally identical to the original React icons, we employ a multi-layered testing strategy:

### A. Mathematical State Verification (Zero-Flakiness)
Instead of relying solely on pixels, we verify the computed transformation matrices of the SVG elements at discrete timeline frames.
1.  **Test Harness:** We instantiate the icon's Dart representation in a virtual test frame.
2.  **State Inspection:** We mock the animation clock ticks and assert that the target path elements (e.g., `path_0`) resolve to the exact `scale`, `rotate`, `x`, `y`, and `opacity` values specified in the JSON schema at key intervals (e.g., at $t = 0.0$ (start), $t = 0.5$ (midpoint), and $t = 1.0$ (completion)).
3.  **Stability:** This test is 100% deterministic and runs in milliseconds, avoiding flakiness due to local font rasterization, subpixel anti-aliasing, or operating system differences.

### B. Visual Golden Diffs (Pixel Fidelity)
To verify that the Dart `CustomPainter` renders the paths and apply transforms identically:
1.  **Screenshot Captures:** We run Reactor widget tests that pump frames to key milestones ($t = 0.0$, $t = 0.5$, and $t = 1.0$) and capture PNG screenshots of the rendered canvas.
2.  **Pixel Comparison:** We compare the captured screenshots against reference baseline PNGs generated from the original `itshover` website/React renders. Any mismatch exceeding a tiny delta threshold (e.g., $< 0.1\%$) fails the test.

### C. State Interruption & Interruptible Timelines
We must test how the animation behaves when the state changes *mid-animation* (e.g., the user hovers on and off quickly).
*   **Assertion:** The test triggers hover start, advances the timeline halfway ($t = 0.5$), triggers hover stop, and asserts that the transition interpolates smoothly from its current position back to idle, rather than jumping abruptly to the start of the stop animation.

