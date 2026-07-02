import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_text/reactor_text.dart';

class ShapedFixedSizeLayoutDelegate extends LayoutDelegate {
  final ui.Size size;
  final ui.Path shape;

  const ShapedFixedSizeLayoutDelegate(this.size, this.shape);

  @override
  get props => (size, shape);

  @override
  Layout performLayout(BoxConstraints constraints, List<Layout> children) {
    return Layout(
      size: size,
      shape: shape,
      children: children.isNotEmpty
          ? [children.first.copyWith(offset: ui.Offset.zero)]
          : null,
    );
  }
}

class CircularImage extends StatelessWidget {
  final String source;
  final double size;
  final double leftPadding;
  final double rightPadding;

  const CircularImage({
    super.key,
    required this.source,
    required this.size,
    this.leftPadding = 16.0,
    this.rightPadding = 14.0,
  });

  @override
  Component? build() {
    final image = useImage(source);
    final double ovalWidth = size + rightPadding;
    final double centerX = leftPadding + ovalWidth / 2;

    final path = ui.Path()
      ..addRect(ui.Rect.fromLTWH(0, 0, centerX, size))
      ..addOval(ui.Rect.fromLTWH(leftPadding, 0, ovalWidth, size));

    return Render(
      painter: CircularImagePainter(image, leftPadding),
      delegate: ShapedFixedSizeLayoutDelegate(
        ui.Size(leftPadding + size + rightPadding, size),
        path,
      ),
    );
  }
}

class CircularImagePainter extends Painter {
  final ui.Image? image;
  final double leftPadding;

  const CircularImagePainter(this.image, this.leftPadding);

  @override
  void draw(
    PaintContext ctx,
    ui.Offset offset,
    Layout layout,
  ) {
    if (image == null) return;

    final canvas = ctx.canvas;
    canvas.save();
    
    final size = layout.size.height;
    final circleRect = ui.Rect.fromLTWH(
      offset.dx + leftPadding,
      offset.dy,
      size,
      size,
    );

    // Circular clipping path
    final clipPath = ui.Path()..addOval(circleRect);
    canvas.clipPath(clipPath);

    final src = ui.Rect.fromLTWH(
      0,
      0,
      image!.width.toDouble(),
      image!.height.toDouble(),
    );

    canvas.drawImageRect(
      image!,
      src,
      circleRect,
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
    canvas.restore();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CircularImagePainter &&
          image == other.image &&
          leftPadding == other.leftPadding);

  @override
  int get hashCode => Object.hash(image, leftPadding);
}

class PretextDropCapView extends StatelessWidget {
  const PretextDropCapView({super.key});

  @override
  Component? build() {
    final theme = useContext(themeContext);

    const double dropCapX = 430.0;

    final List<Component> children = [
      // 1. The Circular Image itself (starting at left: 0 to touch left edge)
      const Positioned(
        left: 0,
        top: 10,
        width: 446, // leftPadding (16) + size (400) + rightPadding (30)
        height: 400,
        child: CircularImage(
          source: 'assets/images/princess_and_pond.png',
          size: 400,
          leftPadding: 16.0,
          rightPadding: 30.0,
        ),
      ),

      // 2. The Drop Cap "B"
      Positioned(
        left: dropCapX,
        top: 0,
        width: 90,
        height: 144,
        child: Text(
          "B",
          style: theme.textTheme.displayLarge.copyWith(
            fontSize: 130,
            fontFamily: 'MedievalSharp',
            fontWeight: ui.FontWeight.w400,
            color: const ui.Color(0xFF7E5B37),
          ),
        ),
      ),
    ];

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: ui.Color(0xFFF4ECCF),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Centered Title
            Center(
              heightFactor: 1.0,
              child: Text(
                "The Princess & The Pond",
                style: theme.textTheme.headlineMedium.copyWith(
                  fontFamily: 'MedievalSharp',
                  fontSize: 22,
                  fontWeight: ui.FontWeight.w400,
                  color: const ui.Color(0xFF4A3525),
                ),
              ),
            ),
            const SizedBox(height: 24),
            // The RichText body containing fairytale story text
            Expanded(
              child: DefaultTextStyle(
                style: const TextStyle(
                  fontFamily: 'Almendra',
                  fontSize: 36,
                  height: 1.33333,
                  color: ui.Color(0xFF4A3525),
                ),
                child: RichText(
                  alignment: Alignment.topLeft,
                  text: const TextSpan(
                    text:
                        "eyond the high stone walls of the Silver Citadel, where the "
                        "wild clover grows thick and the air smells of "
                        "jasmine, Princess Elara found her secret "
                        "sanctuary. It was a small, hidden pond "
                        "shaded by weeping willows that dipped their "
                        "emerald fingers into the cool, still water.\n\n"
                        "On this particular morning, as she sat by the mossy bank, "
                        "a sudden ripple disturbed the glassy surface. From beneath "
                        "a broad lily pad, a pair of bulging, curious eyes emerged...",
                  ),
                  children: children,
                ),
              ),
            ),
          ],
        ),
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

    final bounds = path.getBounds();

    return Padding(
      padding: const EdgeInsets.all(24),
      child: RichText(
        text: const TextSpan(
          text: "The dragon flew over the text, forcing the words to "
              "retreat before its majestic path. As it moved, the "
              "sentences broke and reformed, creating a dynamic "
              "editorial landscape that would have been impossible "
              "with standard layout engines. The future of Reactor "
              "typography is here, and it is shaped like a dragon. "
              "Wrap your words around the fire and see them glow.",
        ),
        children: [
          Positioned(
            left: bounds.left,
            top: bounds.top,
            width: bounds.width,
            height: bounds.height,
            child: Render(
              painter: DragonPainter(path, bounds),
              delegate: ShapedFixedSizeLayoutDelegate(bounds.size, path),
            ),
          ),
        ],
      ),
    );
  }
}

class DragonPainter extends Painter {
  final ui.Path path;
  final ui.Rect bounds;

  const DragonPainter(this.path, this.bounds);

  @override
  void draw(
    PaintContext ctx,
    ui.Offset offset,
    Layout layout,
  ) {
    ctx.canvas.drawPath(
      path.shift(offset - bounds.topLeft),
      ui.Paint()
        ..color = ctx.theme.resolve(ThemeColor.accent).withValues(alpha: 0.3),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DragonPainter && path == other.path && bounds == other.bounds);

  @override
  int get hashCode => Object.hash(path, bounds);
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
          Text("Rich Note (Atomic Spans)",
              style: theme.textTheme.headlineSmall),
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
                const TextSpan(
                    text: " mention. It will never break mid-word. "),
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

class PretextShrinkwrapView extends StatelessWidget {
  const PretextShrinkwrapView({super.key});

  @override
  Component? build() {
    final theme = useContext(themeContext);

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: ui.Color(0xFF1E1E1E),
      ),
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              heightFactor: 1.0,
              child: Text(
                "Speculative Shrinkwrap Width Solver",
                style: theme.textTheme.headlineMedium.copyWith(
                  fontWeight: ui.FontWeight.bold,
                  color: const ui.Color(0xFFFFFFFF),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              heightFactor: 1.0,
              child: Text(
                "Demonstrating the difference between standard full-width layout and shrinkwrap-solved layout.",
                style: theme.textTheme.bodyMedium.copyWith(
                  color: const ui.Color(0xFFAAAAAA),
                ),
              ),
            ),
            const SizedBox(height: 48),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Column 1: shrinkWrap = false
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "shrinkWrap: false",
                          style: theme.textTheme.titleMedium.copyWith(
                            color: const ui.Color(0xFFE57373),
                            fontWeight: ui.FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Single-line example
                        Render(
                          constraints: const BoxConstraints(
                            minWidth: 0,
                            maxWidth: 300,
                            minHeight: 0,
                            maxHeight: 100,
                          ),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: const ui.Color(0xFF2C2C2C),
                              border: Border.all(
                                color: const ui.Color(0xFFE57373),
                                width: 2,
                              ),
                              borderRadius: const BorderRadius.all(8),
                            ),
                            child: const Padding(
                              padding: EdgeInsets.all(16),
                              child: RichText(
                                sync: true,
                                shrinkWrap: false,
                                text: TextSpan(
                                  text: "Short text.",
                                  style: TextStyle(
                                    fontSize: 24,
                                    color: ui.Color(0xFFFFFFFF),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Multi-line example
                        Render(
                          constraints: const BoxConstraints(
                            minWidth: 0,
                            maxWidth: 300,
                            minHeight: 0,
                            maxHeight: 200,
                          ),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: const ui.Color(0xFF2C2C2C),
                              border: Border.all(
                                color: const ui.Color(0xFFE57373),
                                width: 2,
                              ),
                              borderRadius: const BorderRadius.all(8),
                            ),
                            child: const Padding(
                              padding: EdgeInsets.all(16),
                              child: RichText(
                                sync: true,
                                shrinkWrap: false,
                                text: TextSpan(
                                  text: "A paragraph of text that wraps across multiple lines of the layout.",
                                  style: TextStyle(
                                    fontSize: 20,
                                    height: 1.3,
                                    color: ui.Color(0xFFFFFFFF),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Column 2: shrinkWrap = true
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "shrinkWrap: true",
                          style: theme.textTheme.titleMedium.copyWith(
                            color: const ui.Color(0xFF81C784),
                            fontWeight: ui.FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Single-line example
                        Render(
                          constraints: const BoxConstraints(
                            minWidth: 0,
                            maxWidth: 300,
                            minHeight: 0,
                            maxHeight: 100,
                          ),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: const ui.Color(0xFF2C2C2C),
                              border: Border.all(
                                color: const ui.Color(0xFF81C784),
                                width: 2,
                              ),
                              borderRadius: const BorderRadius.all(8),
                            ),
                            child: const Padding(
                              padding: EdgeInsets.all(16),
                              child: RichText(
                                sync: true,
                                shrinkWrap: true,
                                text: TextSpan(
                                  text: "Short text.",
                                  style: TextStyle(
                                    fontSize: 24,
                                    color: ui.Color(0xFFFFFFFF),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Multi-line example
                        Render(
                          constraints: const BoxConstraints(
                            minWidth: 0,
                            maxWidth: 300,
                            minHeight: 0,
                            maxHeight: 200,
                          ),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: const ui.Color(0xFF2C2C2C),
                              border: Border.all(
                                color: const ui.Color(0xFF81C784),
                                width: 2,
                              ),
                              borderRadius: const BorderRadius.all(8),
                            ),
                            child: const Padding(
                              padding: EdgeInsets.all(16),
                              child: RichText(
                                sync: true,
                                shrinkWrap: true,
                                text: TextSpan(
                                  text: "A paragraph of text that wraps across multiple lines of the layout.",
                                  style: TextStyle(
                                    fontSize: 20,
                                    height: 1.3,
                                    color: ui.Color(0xFFFFFFFF),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
