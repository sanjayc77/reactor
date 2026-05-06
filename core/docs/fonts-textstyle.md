# Fonts and TextStyle Design

This document captures the design philosophy and roadmap for typography in Reactor.

## Core Philosophy
Reactor aim for "90% visual impact" with minimal engineering overhead. High-end typography is achieved primarily through three levers:
1. **Typeface Selection** (Font Family)
2. **Leading** (Line Height)
3. **Tracking** (Letter Spacing)

By focusing on these three, we can recreate complex typographic designs (like design system specimens) without implementing the full complexity of OpenType feature engines.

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
- **Hanging Punctuation**: Allowing quotation marks or bullets to sit outside the text block alignment.

### 3. Advanced Justification
- **Hyphenation**: Breaking words across lines to maintain even word spacing.
- **Sub-pixel Kerning**: Fine-tuning the space between specific pairs of letters (e.g., "AV").

## Implementation Notes
- **FontManager**: Acts as a bridge to `dart:ui.loadFontFromList`. Users must manually register font bytes.
- **ParagraphBuilder**: Reactor uses the native `dart:ui.ParagraphBuilder` to handle layout and line-breaking.
