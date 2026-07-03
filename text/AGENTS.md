# Reactor Text Architecture & Developer Orientation Guide

This document serves as the primary technical specification, architectural blueprint, and developer orientation guide for the `reactor_text` package. 

---

## 1. Project Overview
`reactor_text` is a high-performance, reactive rich-text layout and rendering engine built specifically for the **Reactor framework**. It bypasses standard Flutter rendering pipelines and works directly with `dart:ui` layout primitives and the `dart_pretext` layout engine.

### Core Goals
- **Declarative Rich Text**: Full support for hierarchical `TextSpan` trees with mixed font styles, sizes, and colors.
- **Organic Wrap-Around Layouts**: Text flow around arbitrary vector shapes (`ui.Path`), including page contours (inclusion boundaries) and inline child widgets (exclusion zones).
- **Asynchronous Paragraph Preparation**: Native main-thread responsiveness via off-thread text measuring, isolate-based layout compilation, and yielding schedulers.
- **Speculative Sizing**: Adaptive shrink-wrapping that computes the minimum container size needed to fit a block of text without introducing extra line breaks.

---

## 2. Key Architectural Components

### Isolate-Based Text Compilation
Because `ui.ParagraphBuilder.layout()` can only run on the main UI thread, background isolates cannot measure fonts directly. We solved this with a **Recording Font Isolate Architecture**:
1. **Main-Thread Measurement Recording**: Run a fast main-thread recording pass using `_RecordingFont` and the public `engine.prepare` API (takes $< 0.1\text{ms}$). This records every segment, grapheme, and prefix string the layout engine wants to measure.
2. **Batch Resolution**: Resolve all measured text segment widths in a single main-thread batch and send these metrics to a background isolate.
3. **Synchronous Isolate Compilation**: The background isolate processes the text layout synchronously using the pre-compiled width table and returns the fully compiled `PreparedText` structures to the main thread.
4. **Synchronous Fallback**: For short texts ($< 1000$ characters), the isolation overhead is bypassed in favor of a fast main-thread compilation.

### TextStyle ID Registry
To avoid serialization overhead and transfer limitations of sending complex `TextStyle` objects to isolates, we assign a request-scoped integer `styleId` to each unique `TextStyle` on the main thread. The isolate does layout using only these integer IDs, which the main thread maps back to original styles for materialization.

### Responsive Measurement Yielding
A cold-cache load of a very large document is sliced into chunks: the measurement coordinator yields to the event loop (`await null`) after every 50 unique layout calls to keep the UI running at 60fps.

---

## 3. Layout Engine Features & Algorithms

### Multi-Column Flow
Text can flow horizontally across multiple vertical columns:
- Column width is determined by: `(totalWidth - (gap * (columns - 1))) / columns`.
- Lines wrap horizontally to the next column and reset `currentY = 0.0` when the vertical space of the current column is exhausted.

### Path Scanline Cache
To keep layout calculations fast, `PathScanlineCache` caches local scanline intervals for vector paths at a sub-pixel precision of `0.1` px.
- **Composite Cache Keys**: The cache is keyed using a Dart 3 Record `(yLocal, minX, maxX)`. This ensures that in multi-column layouts, queries for different columns (which have different horizontal boundaries) do not clash and share stale values.

### Multi-Point Scanline Sampling
To prevent clipping near curved or diagonal boundaries (e.g. circles, triangles):
- **Inclusion Shapes**: The engine queries shape inclusion bounds at `lineTop`, `yMid`, and `lineBottom` of each line height, taking the **intersection** (`maxLeft`, `minRight`) of the intervals. This guarantees the entire line fits inside the shape.
- **Exclusion Shapes**: Queries child exclusions at `lineTop`, `yMid`, and `lineBottom`, taking the **union** (`minStart`, `maxEnd`) of the intervals. This keeps the line's text clear of the shape's footprint across its entire vertical span.

### Middle Exclusion Zones & Drop Caps
When an exclusion zone (like a drop cap `B` or centered image) is located entirely within the middle of a line:
- Since standard text layout engines do not support splitting a single line of text with a gap, the layout engine chooses the wider of the two remaining gaps (`exStart - bestLeft` vs `bestRight - exEnd`).
- In drop cap layouts, the wider gap is automatically selected (the right side of B), pushing the text next to the drop cap, while below the drop cap the text wraps around the circle.

### Speculative Shrink-Wrap Solver
If `shrinkWrap` is `true`:
- The engine first calculates the number of lines the paragraph takes at `maxWidth`.
- It then executes a binary search (8-10 arithmetic-only steps) to find the minimum width (`targetWidth`) that fits the text without increasing the line count.
- If `shrinkWrap` is `false`, the layout size width defaults to `constraints.maxWidth` (if finite), letting backgrounds, borders, or padding fill the entire parent container.

---

## 4. Navigation & Directory Structure

- **[lib/src/rich_text.dart](file:///Users/sanjay/work/dart-projects/reactor/text/lib/src/rich_text.dart)**:
  - Defines the `RichText` component and its `RichTextLayoutDelegate`.
  - Implements the `_steerTextLines` loop, multi-point scanline queries, and middle exclusion handling.
  - Implements `PathScanlineCache` for native path containment caching.
- **[lib/src/text_engine.dart](file:///Users/sanjay/work/dart-projects/reactor/text/lib/src/text_engine.dart)**:
  - Manages `TextEngine` state, main-thread caches, recording fonts, and isolates.
- **[lib/src/text_span.dart](file:///Users/sanjay/work/dart-projects/reactor/text/lib/src/text_span.dart)**:
  - Implements `TextSpan` tree structure and flattening/serialization routines.
- **[test/rich_text_test.dart](file:///Users/sanjay/work/dart-projects/reactor/text/test/rich_text_test.dart)**:
  - Unit tests for style merging, isolate async preparation, multi-column flows, slicing, shape inclusion/exclusion, and shrink-wrapping.
- **[test/rich_text_exclusion_test.dart](file:///Users/sanjay/work/dart-projects/reactor/text/test/rich_text_exclusion_test.dart)**:
  - Unit tests for child exclusion zone wrapping.
- **[test/screen_diff_test.dart](file:///Users/sanjay/work/dart-projects/reactor/text/test/screen_diff_test.dart)**:
  - Screen diff (golden) tests verifying typography specimens, drop cap wrap-around, dragon diagonal flows, rich notes, and speculative shrink-wrapping.

---

## 5. Pending Tasks & Improvements (TODO)

- [ ] **Vertical Zone Partitioning (Coarse-Grained Batching)**: Modify `_steerTextLines` and `_materializeLines` to group consecutive lines that do not intersect any inclusion/exclusion shapes into single `ui.Paragraph` layout calls. This will reduce native layout bridge overhead by 60–90% in typical shape-wrapping layouts.
- [ ] **Analytical Polygon & Transform Queries**: For interactive or animated shapes (like the dragon flow), avoid querying `PathScanlineCache` (which calls `ui.Path.contains(...)` and thrashes on frame-by-frame path changes). Implement a polygon vertex intersection pass ($O(V)$) on the CPU, making shape animations extremely fast.
- [ ] **Scoped Cache Lifecycle**: Refactor the global `PathScanlineCache` map to be a scoped cache managed by the layout coordinator or delegate, preventing unbounded memory growth when paths are generated dynamically.
- [ ] **Cursor & Selection Hit-Testing**: Implement coordinate-to-grapheme lookup primitives inside `PreparedText` and `RichTextLayoutDelegate` to support cursor placement and text selection overlays.
- [ ] **Enhanced Hyphenation & Knuth-Plass Integration**: Further integrate pretext's global break-balancing strategies with custom hyphenation support.

