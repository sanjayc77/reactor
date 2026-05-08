import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
// ignore: implementation_imports
import 'package:reactor_ui/src/widgets/render.dart';

class PretextDropCapView extends StatelessWidget {
  const PretextDropCapView({super.key});

  @override
  Component? build() {
    final theme = useContext(themeContext);
    
    const dropCapSize = 80.0;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Drop Cap Specimen", style: theme.textTheme.headlineSmall),
          const SizedBox(height: 16),
          Stack(
            children: [
              // The Drop Cap itself
              SizedBox(
                width: dropCapSize,
                height: dropCapSize,
                child: Text(
                  "O",
                  style: theme.textTheme.displayLarge.copyWith(
                    fontSize: dropCapSize,
                    fontWeight: ui.FontWeight.w900,
                    color: ThemeColor.accent,
                  ),
                ),
              ),
              // The flowing text
              RichText(
                effects: [
                  DropCapEffect(
                    width: dropCapSize,
                    height: dropCapSize,
                    padding: 8.0,
                    lines: 4,
                  ),
                ],
                text: const TextSpan(
                  text: "nce upon a time, in a land far, far away, there "
                      "lived a typography engine that could steer lines "
                      "with mathematical precision. It didn't care for "
                      "rectangular boxes; it craved the irregular, the "
                      "organic, and the complex. This is the story of "
                      "how Reactor met Pretext.",
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class PretextDragonFlowView extends StatelessWidget {
  const PretextDragonFlowView({super.key});

  @override
  Component? build() {
    // Define a "Dragon" path (just a triangle for now to test exclusion)
    final path = ui.Path()
      ..moveTo(0, 0)
      ..lineTo(100, 50)
      ..lineTo(0, 100)
      ..close();

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Stack(
        children: [
          RichText(
            effects: [
              ExclusionZoneEffect(path: path, lineHeight: 20),
            ],
            text: const TextSpan(
              text: "The dragon flew over the text, forcing the words to "
                  "retreat before its majestic path. As it moved, the "
                  "sentences broke and reformed, creating a dynamic "
                  "editorial landscape that would have been impossible "
                  "with standard layout engines. The future of Reactor "
                  "typography is here, and it is shaped like a dragon. "
                  "Wrap your words around the fire and see them glow.",
            ),
          ),
          // Draw the "Dragon" for visual reference
          Render(
            draw: (canvas, offset, layout, theme) {
              canvas.drawPath(
                path.shift(offset),
                ui.Paint()
                  ..color =
                      theme.resolve(ThemeColor.accent).withValues(alpha: 0.3),
              );
            },
          ),
        ],
      ),
    );
  }
}

class PretextRichNoteView extends StatelessWidget {
  const PretextRichNoteView({super.key});

  @override
  Component? build() {
    final theme = useContext(themeContext);
    
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Rich Note (Atomic Spans)", style: theme.textTheme.headlineSmall),
          const SizedBox(height: 16),
          RichText(
            text: TextSpan(
              children: [
                const TextSpan(text: "Check out this "),
                TextSpan(
                  text: "@Pretext",
                  atomic: true,
                  style: theme.textTheme.bodyMedium.copyWith(
                    color: ThemeColor.secondary,
                    fontWeight: ui.FontWeight.w800,
                  ),
                ),
                const TextSpan(text: " mention. It will never break mid-word. "),
                const TextSpan(text: "We can also have "),
                TextSpan(
                  text: " Pills and Chips ",
                  atomic: true,
                  style: theme.textTheme.bodySmall.copyWith(
                    color: ui.Color(0xFFFFFFFF),
                  ),
                ),
                const TextSpan(text: " flowing seamlessly in the layout."),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
