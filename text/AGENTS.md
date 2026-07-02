# Reactor Text Agent Instructions & Session Handoff

This document acts as the agent handoff and orientation guide for the `reactor_text` package. It carries the roadmap, iterations log, and key architectural decisions.

---

## Current Roadmap & Status

### Phase 1: Core Performance Fixes & Caching
- [x] Fix Font Cache-Miss Bug by overriding `operator ==` and `hashCode` on `_Font`.
- [x] Implement request-scoped `TextStyle` Registry (Style IDs) and `SerializedTextFragment` models.
- [x] Implement `_RecordingFont` to collect measurement keys upfront using only public APIs.
- [x] Implement one-way background isolate compilation via `TextEngine.prepareRichAsync`.
- [x] Implement `usePreparedText` hook and automatic synchronous fallback in `RichText` for short texts (< 1000 chars) to prevent isolate overhead.
- [x] Add main-thread yielding (`await null` every 50 misses) to keep UI running smoothly at 60fps during cold-cache loads.

### Phase 2: Slicing & Continuation Patterns
- [x] Add `startLine` and `maxLines` parameters to `RichText` and `RichTextLayoutDelegate`.
- [x] Implement fast arithmetic walk of layout cursor to `startLine` (takes microseconds).
- [x] Restrict materialized lines output to `maxLines`, adjusting bounds tightly.
- [x] Add layout cache validation for slicing parameters.
 
### Phase 3: Advanced Layouts (Columns & Shapes)
- [x] Implement **Multi-Column Flow** horizontally across vertical columns.
  - Calculate `columnWidth = (totalWidth - (gap * (columns - 1))) / columns`.
  - Wrap coordinates horizontally and reset `currentY = 0` when vertical space is exhausted.
- [x] Implement **Shape Inclusion** via scanline coarse-to-fine binary search sampling on `ui.Path`.
  - Coarse sample every 16px using `Path.contains(Offset(x, yMid))` to locate intervals, then binary-search transitions.
 
### Phase 4: Speculative Shrinkwrap
- [x] Implement speculative width binary search layout solver (8-10 arithmetic-only steps).
- [x] Integrate `shrinkWrap` flag in `RichText` layout flow.
 
### Phase 5: Verification & Gallery Views
- [ ] Implement `pretext_shrinkwrap` view in the gallery app.
- [ ] Update other gallery views (`pretext_drop_cap`, `pretext_dragon_flow`, `pretext_rich_note`) to use the new APIs.
- [x] Run unit and screen diff tests to verify layout correctness.
 
---
 
## Architectural Decisions & Reasoning

### 0. First-Class `Layout.shape` Boundary Representation
- **Problem**: Passing custom shapes (like vector graphic contours) down layout hierarchies for hit testing, clipping, and text wrapping usually requires duplicating path declarations or wrapping them in nested type-unwrapped custom data objects.
- **Chosen Design**: We added `ui.Path? shape` directly to the core `Layout` class. Modifiers like `Positioned` preserve it during `copyWith` passes. This allows the layout engine's default `hitTest` implementation to automatically fall back to `shape.contains` when present, enabling pixel-perfect hit-testing and borders out of the box.

### 0.5. Path Scanline Caching
- **Problem**: Calling native `ui.Path.contains` 70+ times per line on every frame tick during scroll or transform animations would cause performance bottlenecks.
- **Chosen Design**: We implemented `PathScanlineCache` that maps static paths to local scanline intervals with a sub-pixel precision of `0.1` px. Translation/scaling animations map global coordinates back to local coordinates, achieving 100% cache hits and requiring 0 bridge crossings to native code.

### 1. One-Way Recording Font Isolate Architecture
- **Problem**: Background isolates cannot call `ui.ParagraphBuilder.layout()`.
- **Rejected Alternative**: A bidirectional handshake where the isolate makes asynchronous calls back to the main thread for every segment batch. Rejected due to port messaging complexity, event-loop latency, and the need to import package-private APIs (`dart_pretext/src/analysis.dart`).
- **Chosen Design**: Run a fast main-thread recording pass using `_RecordingFont` and the public `engine.prepare` API (takes $< 0.1\text{ms}$). This records every segment, grapheme, and prefix string the engine wants to measure. We resolve all widths in a single main-thread batch and pass them to the isolate. The isolate compiles the `PreparedText` data structures completely synchronously in a one-way operation.

### 2. Style ID Registry
- **Problem**: `TextStyle` objects reference native `dart:ui` pointers and cannot be easily sent to isolates.
- **Chosen Design**: We build a request-scoped list of unique `TextStyle` references on the main thread and pass integer `styleId`s to the isolate. The isolate processes them as simple integers and returns the compiled lists with `styleId` lists. The main thread maps the integers back to the original `TextStyle` references. This reduces port payloads and avoids complex style serialization schemas.

### 3. Responsive Measurement Yielding
- **Problem**: A cold-cache load of a very large document requires many layout calls, which could block the main thread and cause frame drops.
- **Chosen Design**: The measurement coordinator yields to the event loop (`await null`) after every 50 unique layout calls. This slices the work into 1ms chunks, giving the engine time to process frame ticks, animations, and inputs.

---

## Phase 5 Gallery Views Guidance

When implementing Phase 5 in [pretext_gallery_views.dart](file:///Users/sanjay/work/dart-projects/reactor/text/example/gallery/lib/src/views/pretext_gallery_views.dart):

1. **`PretextDropCapView`**:
   - Currently uses a manual mathematical loop to generate a stepped list of `SizedBox` exclusion zone children.
   - Refactor it to use the new columns flow and shape inclusion boundary.

2. **`PretextDragonFlowView`**:
   - Currently draws a static `DragonPainter` path inside a rectangular bounding box.
   - Refactor it to pass the `Path` shape directly to a child layout (e.g. using a custom widget or `VectorGraphic` that sets `Layout.shape`), allowing `RichText` to wrap text organically around the dragon's curves instead of a rectangular box.

3. **`pretext_shrinkwrap` (New View)**:
   - Create a side-by-side or toggled layout showing a `RichText` component with `shrinkWrap: true` vs `shrinkWrap: false` to visually demonstrate the width solver adapting to short and wrapped text blocks.

---

## File Structure & Navigation

- [lib/src/rich_text.dart](file:///Users/sanjay/work/dart-projects/reactor/text/lib/src/rich_text.dart): Public widget API, `usePreparedText` hook, layout cache, and delegate coordination.
- [lib/src/text_engine.dart](file:///Users/sanjay/work/dart-projects/reactor/text/lib/src/text_engine.dart): `TextEngine` class, synchronous and asynchronous preparation runners, main-thread cache, recording font, and isolate entry point.
- [lib/src/text_span.dart](file:///Users/sanjay/work/dart-projects/reactor/text/lib/src/text_span.dart): `TextSpan` tree structure, span flattening, serialization models.
- [test/rich_text_test.dart](file:///Users/sanjay/work/dart-projects/reactor/text/test/rich_text_test.dart): Unit tests for styling, slicing, and isolate async preparation.
