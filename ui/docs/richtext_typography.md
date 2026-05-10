# Advanced Typography Design: RichText & Pretext

This document outlines the technical design for extending `RichText` with advanced typographic features enabled by the `pretext` engine's "steered" layout architecture.

## Core Philosophy: Text as a Stream

Standard UI frameworks treat text as a monolithic block. In Reactor, we treat text as a **measured stream of segments** that can be steered into arbitrary geometric coordinates. This decoupling of text analysis (Preparation) from spatial placement (Steering) enables editorial layouts previously reserved for desktop publishing software.

---

## Proposed API

```dart
class RichText extends StatelessWidget {
  // --- Data Inputs ---
  final TextSpan? text;          // Raw input (auto-prepares)
  final PreparedText? prepared;  // Pre-analyzed input for continuation patterns

  // --- Layout Controls ---
  final int columns;             // Number of columns to flow into
  final double columnGap;        // Horizontal space between columns
  final ui.Path? shape;          // Geometric boundary (Inclusion zone)
  final TextAlign textAlign;     // Support for justify, left, right, center
  final TextBreakStrategy breakStrategy; // Greedy vs. Balanced
  final bool shrinkWrap;         // Binary-search for tightest bubble width

  // --- Range Controls ---
  final int startLine;           // Index to start rendering from
  final int? maxLines;           // Limit the number of lines consumed

  // --- Spatial Interactions ---
  final List<Component>? children; // Exclusion zones (Obstacles)
}

enum TextBreakStrategy {
  greedy,   // Fast, line-by-line breaking
  balanced, // Global Knuth-Plass optimization
}
```

---

## Feature Specifications

### 1. Justification (Greedy vs. Global)
Typographic quality is determined by how line breaks are calculated.

- **Greedy Justification (Standard)**: Breaks text line-by-line. It fills a line until it can't fit anymore, then stretches the remaining words. This often results in "rivers" of whitespace and uneven texture between adjacent lines.
- **Global Justification (Knuth-Plass)**: The `pretext` engine's hallmark. It analyzes the entire paragraph (or column) as a whole, finding the set of break points that minimizes "total badness" (variance in word spacing) across all lines.

#### Implementation Strategy
To achieve "Magazine-quality" justification, the steering logic must be decoupled from materialization:
1. **Geometric Sweep**: `RichText` first computes an array of available widths for the entire paragraph space (considering shapes and exclusions).
2. **Global Solve**: This array is passed to the `engine.solveParagraph` (Knuth-Plass) method.
3. **Optimized Materialization**: The resulting break points are then used to build the final `ui.Paragraph` objects. Using `TextAlign.justify` on these optimized lines ensures a perfectly uniform texture.

### 2. Multi-Column Flow
Columns allow text to wrap vertically within a single component.
- **Algorithm**:
    1. Calculate `columnWidth = (totalWidth - (gap * (columns - 1))) / columns`.
    2. Maintain a `currentColumn` index.
    3. When `currentY` exceeds the component height or a per-column limit, reset `currentY = 0` and increment `currentX` by `columnWidth + gap`.
    4. Continue steering from the previous cursor position.

### 3. Geometric Inclusion (`shape`)
Traditional text is rectangular. Using `shape`, text can be "poured" into any `ui.Path`.
- **Logic**: For every line at `currentY`, calculate the intersection of the horizontal line segment `[0, maxWidth]` with the provided `shape`.
- **Implementation**: 
    - Use `Path.contains` or scan-line intersection to find the valid `start` and `end` X-coordinates for the current `lineHeight` window.
    - Update the steering `bestX` and `bestWidth` to match this intersection.

### 4. Continuation Pattern (Slicing)
Enables text to flow across disjointed UI elements (e.g., flowing from a sidebar on page 1 to the main body on page 2).
- **Architecture**:
    - `usePreparedText(span)` analyzes the text once at a high level.
    - `RichText` instances consume slices of this `PreparedText` using `startLine` and `maxLines`.
    - This allows for "Editorial Obstacles" (like full-width images or pull-quotes) to be placed between chunks of text without losing the flow cursor.

### 5. Shrinkwrap & Bubble Layout
Standard `fit-content` layout often leaves wasted space in multi-line bubbles because it only matches the width of the single longest line.

- **Objective**: Find the absolute minimum width for a block of text that preserves the current line count and line breaks.
- **Algorithm**:
    1. **Baseline**: Run a standard steering pass at `maxWidth` to determine the target `lineCount`.
    2. **Binary Search**: Perform a binary search on the width constraint. For each step, run a "light" steering pass (using `walkLineRanges`) to check if the `lineCount` remains stable.
    3. **Tight Fit**: The smallest width that doesn't increase the line count is used for the final `Layout` size.
- **Performance**: Because `PreparedText` segments are already measured, 5-7 steering passes take less than 1ms for typical message-sized text.

---

## Performance & Caching

### Deep Layout Caching
Because steering and materialization are computationally more expensive than simple layout, the `_RichTextCache` must be extended to track:
- `PreparedText` identity.
- `startLine` and `maxLines`.
- The geometric `shape` (if applicable).
- Column configuration.

If the `PreparedText` metrics and the spatial constraints are identical, the widget skips the entire line-breaking and paragraph-building pipeline ($O(1)$ layout).

### Adaptive Performance Strategies
To maintain 60fps during intense interactions:
1. **Hysteresis Resize**: During active window resizing, the framework can temporarily force `TextBreakStrategy.greedy`. Once the resize interaction ends ("settles"), a final `balanced` solve is performed to restore typographic quality.
2. **Visible Slicing**: By using the `startLine` and `maxLines` continuation pattern, the solver only operates on the visible subset of a long document, keeping $N$ small and the $O(N^2)$ impact negligible.

### Lazy Steering
For extremely long documents, `RichText` can implement **Lazy Steering**:
- Only calculate the geometry for lines currently within the `startLine` to `startLine + maxLines` window.
- Since segments are pre-measured, we can jump to any `startLine` efficiently.

---

## Implementation Roadmap

### 1. Code Organization
To support these features, text logic should be relocated to `lib/src/widgets/text/`:
- `rich_text.dart`: Public Widget API and coordination.
- `text_painter.dart`: Materialization of `ui.Paragraph` objects.
- `text_steering.dart`: Core line-breaking engine and `TextBreaker` interface.
- `text_solver.dart`: Knuth-Plass global optimization.
- `text_geometry.dart`: Shape/Path intersection and "Geometric Sweep" mapping.
- `text_cache.dart`: Specialized layout caching.

### 2. Sequencing Phases
1. **Foundation**: Refactor `RichText` into the multi-file structure. Decouple the breaker from the materializer.
2. **Geometric Sweep**: Implement the mapping logic for available widths. Enable **Multi-Column Flow**.
3. **Global Solver**: Integrate Knuth-Plass for **Balanced Justification**.
4. **Geometric Inclusion**: Implement path-intersection for **Shapes**.
5. **Speculative Pass**: Implement binary-search for **Shrinkwrap**.
6. **Continuation**: Refactor API to support **Text Slicing** and pre-injected `PreparedText`.
