# Technical Design: Pretext Typography Engine for Reactor

This document outlines the technical design for integrating the **Pretext** text engine into Reactor. This integration enables advanced typographic capabilities such as Drop Caps, Exclusion Zones, and custom line-steering that are not natively supported by `ui.ParagraphBuilder`.

## 1. Background & Goals

Standard Flutter/Dart text layout via `ui.Paragraph` is a "Black Box" operation. Once `layout()` is called with a `maxWidth`, the engine performs shaping and line-breaking for the entire block at that fixed width. This makes "Editorial" layouts (text flowing around obstacles) nearly impossible without awkward string-splitting hacks.

### Goals:
- **Variable Line Widths**: Allow steering the width and offset of every line individually.
- **Composable Effects**: Build a pipeline of typographic effects (Drop Caps, Justification, etc.).
- **High Performance**: Perform layout via pure arithmetic over cached segment widths.
- **Reactor Alignment**: Leverage Reactor's reactive reconciliation and spatial reduction systems.

---

## 2. Architecture Overview

The design follows the `prepare` / `layout` split established by the original Pretext library.

### 2.1 The Measurement Seam (The "Atomic" Ruler)
To ensure Pretext's arithmetic layout matches the platform's real-world rendering, we provide a `MeasureFunc` glue:
```dart
typedef MeasureFunc = double Function(String text, TextStyle style);
```
> [!IMPORTANT]
> **Single-Line Constraint**: The `text` passed here is **guaranteed to be single-line**. It represents an atomic segment (a word, a cluster of spaces, or a CJK grapheme).
> 
> **Rationale**: 
> 1. **Ownership of Layout**: Pretext is the line-breaker. If `MeasureFunc` allowed multiline layout, it would mean the platform engine is making the breaking decisions, which defeats the purpose of "steering" each line's width.
> 2. **Shaping Integrity**: For complex scripts (Arabic, Indic), we measure at the word/cluster level. This ensures that the platform's shaping engine can still apply contextual glyph substitutions and ligatures within the segment. 
> 3. **Bidi Handling**: Each segment is assigned a Bidi level by the engine. During materialization, these levels are used to reorder segments on the line before rendering, maintaining correct RTL/LTR visual order while Pretext manages the horizontal wrap.

### 2.2 The Preparation Phase (Engine vs. Glue)
This phase is orchestrating the heavy lifting before the hot-path layout.

- **Flattening (Reactor Glue)**: We flatten the `PretextSpan` tree into a flat stream of styled fragments. This is the entry point for the engine.
- **Segmentation (dart_pretext Engine)**: The engine splits text into semantic segments (words, spaces, glue, soft-hyphens).
- **Measurement (Reactor Glue)**: The engine calls our provided `MeasureFunc` for each unique segment/style pair. We use `ui.ParagraphBuilder` here to ensure 1:1 accuracy with platform rendering.
- **Bidi (dart_pretext Engine)**: The engine classifies Bidi levels for RTL support using its internal Unicode data.
- **Caching (Reactor Glue)**: We cache the resulting `PreparedText` handle at the widget level to ensure it only happens when the text/style structure actually changes.

### 2.3 The Layout Phase (Hot Path)
- **Arithmetic Walker**: A greedy line-breaker that consumes segments until it hits the `maxWidth`.
- **Steering**: A callback or effect stack that modifies the `maxWidth` and `offsetX` per line.
- **Materialization**: Turning segment ranges back into drawable text fragments.

---

## 3. The Unified RichText Path

Rather than creating a standalone `RichNote` widget, we propose migrating Reactor's `RichText` to be powered by the **Pretext Engine**.

### 3.1 Why Unify?
- **Seamless Upgrades**: Developers can add advanced effects (Drop Caps, Balancing) to existing `RichText` blocks without refactoring.
- **Atomic Spans**: Native support for "Pills" and "Chips" (as seen in the Pretext Rich Note demo) by marking spans as `atomic`.
- **Feed Performance**: Ideal for virtualized cards and masonry layouts where $O(1)$ height calculation is critical.

### 3.2 Component Hierarchy
- **`Text`**: Remains a lightweight wrapper around `ui.ParagraphBuilder` for single-style labels.
- **`RichText`**: Becomes the high-level entry point for the Pretext Engine, accepting `PretextSpan` trees and an optional `effects` pipeline.

---

## 4. Public API Surface

### 3.1 `PretextSpan` (Structural Richness)
Mirrors `TextSpan` for familiar composability.
```dart
class PretextSpan {
  final String? text;
  final TextStyle? style;
  final List<PretextSpan>? children;
  // ...
}
```

### 3.2 `Pretext` (High-Level Widget)
The consumer-facing widget for 90% of use cases.
```dart
class Pretext extends StatelessWidget {
  final PretextSpan text;
  final List<PretextEffect> effects;
  // ...
}
```

### 3.3 `PretextBuilder` (Low-Level Control)
Exposes the layout loop for bespoke effects.
```dart
class PretextBuilder extends StatelessWidget {
  final PretextSpan text;
  final Widget Function(BuildContext context, PretextLayoutState layout) builder;
}

abstract class PretextLayoutState {
  int get currentLineIndex;
  double get currentY;
  bool get hasNext;
  
  LineRange computeNextLine({required double width});
  MaterializedLine materialize(LineRange range);
  void walkLines(double maxWidth, void Function(LineRange) onLine);
}
```

---

## 4. Composable Typographic Effects

Effects are implemented as `LineSteerer` functions that are applied in the layout loop.

### 4.1 `DropCapEffect`
- **Logic**: For the first $N$ lines, it reserves space for a `dropCap` component.
- **Richness**: Supports arbitrary `Component` children (Images, SVGs, or ornate text).
- **Wrap Style**: If the child `Yeets` a `Path` or `Shape`, the text can perform a tight wrap around the component's contours instead of a simple rectangle.

### 4.2 `ExclusionZoneEffect` (Complex Shapes)
- **Spatial Gather**: Gathers all `Shape` objects (Rects, RRects, Paths) from the spatial context using Reactor's `Gather` system.
- **Scanline Sampling**: For each line `[y, y + lineHeight]`, it calculates the horizontal intersection range `[minX, maxX]` of the gathered shapes.
- **Fast-Path Optimization**: 
    1. Check `BoundingBox` intersection.
    2. If true, perform granular sampling (e.g. `path.contains` at intervals) to determine exact per-line offsets.

---

## 5. Performance & Caching

1.  **Prepared Handle**: `PreparedText` is cached via `useMemo` based on the `text` and `style` content. It is only invalidated if the source text or global styles change.
2.  **Arithmetic Hot-Path**: Resizing the window only triggers the **Layout Phase** (pure arithmetic), which is $O(n)$ where $n$ is the number of segments, making it extremely fast.
3.  **Segment Cache**: Segment widths are cached across `Pretext` instances to avoid redundant `ui.ParagraphBuilder` calls for common words/fonts.

---

---

## 7. Comparison with `flutter_pretext`

While `flutter_pretext` is the standard Flutter wrapper for this engine, Reactor's implementation offers several architectural advantages:

| Feature | `flutter_pretext` | Reactor `Pretext` |
| :--- | :--- | :--- |
| **Obstacles** | Manual list passing | **Automatic**: via `Gather`/`Yeet` spatial reduction. |
| **Rich Text** | Minimal/External | **Native**: Recursive `PretextSpan` tree flattening. |
| **Composability** | Rigid high-level widgets | **Fluid**: Pipeline of `LineSteerer` effects. |
| **State Management** | Standard Flutter state | **Topological**: Integrated with Reactor's priority-queue reconciler. |

### 7.1 Spatial Integration (The "Killer Feature")
In `flutter_pretext`, flowing text around a logo requires the parent to know about both the logo and the text block. In Reactor:
1. The `Logo` widget calls `useCapture(textObstacleContext, logoBounds)`.
2. The `Pretext` widget uses `ExclusionZoneEffect`, which internally calls `useGather(textObstacleContext)`.
3. The text automatically flows around the logo, regardless of where they are in the component tree, as long as they share a spatial boundary.

---

## 8. Showcase Mapping (Inspiration from chenglou.me/pretext)

Our design is specifically architected to handle the high-end typographic scenarios demonstrated in the original library:

### 8.1 Bubbles (Shrinkwrap)
- **Challenge**: Fitting a multiline bubble to its tightest width.
- **Handling**: A `ShrinkwrapEffect` will use `walkLines` to speculatively test widths. Because `layout()` is arithmetic-only, it can binary-search for the "tightest fit" width in sub-millisecond time during the build phase.

### 8.2 Editorial Flow (Irregular Obstacles)
- **Challenge**: Flowing text around complex, non-rectangular shapes.
- **Handling**: Reactor's **Spatial Reduction** is the bridge. Obstacles (like a static dragon SVG or Path) `Yeet` their complex bounds. The `ExclusionZoneEffect` `Gathers` them and uses scanline sampling to calculate per-line offsets, ensuring text flows into the negative space of the shape.

### 8.3 Rich Note (Atomic Pills & Bidi)
- **Challenge**: Handling chips/tags that shouldn't break, and mixed RTL/LTR.
- **Handling**: 
    - **Atomic Spans**: `PretextSpan` supports an `atomic` flag. The engine treats these as single unbreakable segments.
    - **Bidi**: The engine assigns bidi levels to segments; our materialization pass reorders them for the correct visual flow (RTL/LTR) before rendering.

### 8.4 Virtualization & Masonry
- **Challenge**: Pre-calculating height for thousands of items.
- **Handling**: The `prepare()` phase is done once. The `layout()` phase is then used by the virtualization host to get the $O(1)$ height of every item in the list, enabling perfect scrolling without guesstimates.

---

## 10. Verification & Gallery Views

We will implement the following views in the `ui/examples/gallery` app to verify the engine and provide regression targets for visual diff testing.

### 10.1 `pretext_drop_cap`
- **Goal**: Verify ornate drop cap alignment and contour wrap.
- **Content**: A classic editorial spread with a character-based drop cap vs. an SVG-based drop cap with flourished edges.

### 10.2 `pretext_dragon_flow`
- **Goal**: Verify path-based exclusion for irregular shapes.
- **Content**: A static "Dragon" `Path` rendered over a text block. The text must flow precisely around the irregular wings, tail, and body, demonstrating accurate scanline sampling.

### 10.3 `pretext_shrinkwrap`
- **Goal**: Verify the "tightest fit" binary search logic.
- **Content**: A series of chat bubbles where the width is optimized to remove "trailing whitespace" on the final line without increasing the total line count.

### 10.4 `pretext_rich_note`
- **Goal**: Validate the unified `RichText` and atomic span logic.
- **Content**: A card containing mixed styles, clickable mentions, and "Atomic Pills" that must never be broken across lines.

### 10.5 `pretext_virtual_masonry`
- **Goal**: Verify $O(1)$ height arithmetic and virtualization.
- **Content**: A scrolling list of 1000+ Pretext items with randomized content and widths, ensuring zero scroll-jumping during high-speed scrolling.

---

## 11. Implementation Strategy

1. **Infrastructure**: Add `dart_pretext` dependency.
2. **Core Glue**: Implement `ReactorPretextEngine` and the `MeasureFunc` (ParagraphBuilder bridge).
3. **Component Layer**: Implement `PretextSpan` tree and the unified `RichText` widget.
4. **Effects Pipeline**: Implement `DropCapEffect` and `ExclusionZoneEffect` (with Shape Sampling).
5. **Gallery Integration**: Build the 5 verification views listed in Section 10.
6. **Validation**: Run visual diff tests across all Gallery views to ensure platform parity.

