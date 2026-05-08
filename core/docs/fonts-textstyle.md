# Fonts and TextStyle Design

This document captures the design philosophy and roadmap for typography in Reactor.

## Core Philosophy
Reactor aim for "90% visual impact" with minimal engineering overhead. High-end typography is achieved primarily through three levers:
1. **Typeface Selection** (Font Family)
2. **Leading** (Line Height)
3. **Tracking** (Letter Spacing)

By focusing on these three, we can recreate complex typographic designs (like design system specimens) without implementing the full complexity of OpenType feature engines.

### Design System Library Analysis
Based on professional design specimens (e.g., catalog-style layouts), the following capabilities are critical for "pulling off" high-end typography-centric UIs:
- **Spatial Precision**: Typography depends on the white space around it. Missing `gap` in Flex layouts forces awkward manual spacing.
- **Graphic Lines**: Fine horizontal/vertical dividers are often "single-side" borders (e.g., a 0.5pt bottom border for table rows).
- **Wrapping & Grids**: Many typographic elements (tags, swatches) require a `Wrap` layout to handle variable content widths gracefully.
- **Exclusion Zones**: Drop caps require the text layout engine to respect "holes" or "offsets" in the first few lines of a paragraph.

## Current Support
- **FontFamily**: Support for custom fonts registered via `FontManager`.
- **FontSize**: Standard point-sized text scaling.
- **FontWeight**: Mapping to `dart:ui.FontWeight`.
- **FontStyle**: Support for Normal and Italic variants.
- **LineHeight**: Controlled via `TextStyle.height`.
- **LetterSpacing**: Controlled via `TextStyle.letterSpacing`.
- **RichText**: Support for mixed styles within a single paragraph via `TextSpan`.

## The "Remaining 10%" (Future Roadmap)

When the engine matures, the following advanced typographic features should be considered:

### 1. OpenType Features
Advanced fonts contain metadata for sophisticated glyph substitutions:
- **Ligatures**: Merging characters like "fi", "ff", "fl" for better flow.
- **Small Caps**: Using specially designed small capital letters instead of just shrinking large ones.
- **Oldstyle Figures**: Using numbers with varying heights/descenders (e.g., '1' sitting lower than '7').
- **Stylistic Sets**: Alternative glyph designs for specific characters (e.g., a more decorative '&' or 'g').

### 2. Baseline & Layout
- **Baseline Shift**: Moving specific characters up or down relative to the line's baseline.
- **Drop Caps**: Large initial letters that drop down into multiple lines of text. 
    - *Implementation Strategy*: Leverage `Pretext` (via `dart_pretext`) for arithmetic-based line breaking. Instead of a single `ui.Paragraph`, use the `Pretext` engine to calculate the exact segment ranges for each line, allowing us to vary the `maxWidth` and `offsetX` per line to create the drop-cap "hole".
- **Hanging Punctuation**: Allowing quotation marks or bullets to sit outside the text block alignment.

### 3. Layout & Decoration Support
Typographic excellence requires layout primitives that respect the "rhythm" of the text:
- **Gap Support**: Native `gap` in Flex (Row/Column) to maintain consistent vertical/horizontal rhythm.
- **Individual Border Sides**: Ability to specify `Border.bottom` or `Border.left` for editorial dividers and vertical "accent" lines.
- **Wrap & Flow**: A `Wrap` widget to handle typographic elements that don't fit on a single line but aren't strictly a column.
- **Grid Layout**: A deterministic `Grid` system for specimen-style alignment of numeric data and labels.

### 4. Advanced Justification
- **Hyphenation**: Breaking words across lines to maintain even word spacing.
- **Sub-pixel Kerning**: Fine-tuning the space between specific pairs of letters (e.g., "AV").

## Implementation Notes
- **FontManager**: Acts as a bridge to `dart:ui.loadFontFromList`. Users must manually register font bytes.
- **ParagraphBuilder**: Reactor currently uses `dart:ui.ParagraphBuilder` for standard text.
- **Pretext Integration**: To realize advanced editorial layouts (Drop Caps, Exclusion Zones), Reactor will incorporate the `Pretext` engine (via `dart_pretext`). This allows "steering" each line's width and offset manually while keeping measurement cached and fast.
