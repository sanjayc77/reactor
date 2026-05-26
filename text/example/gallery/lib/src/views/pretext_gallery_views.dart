import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_text/reactor_text.dart';

class CircularImage extends StatelessWidget {
  final String source;
  final double size;

  const CircularImage({
    super.key,
    required this.source,
    required this.size,
  });

  @override
  Component? build() {
    final image = useImage(source);

    return Render(
      measure: (children) {
        return CircularImageLayout(
          size: ui.Size(size, size),
          image: image,
        );
      },
    );
  }
}

class CircularImageLayout extends Layout {
  final ui.Image? image;

  const CircularImageLayout({
    required super.size,
    required this.image,
    super.offset,
    super.children,
    super.data,
    super.transform,
    super.opacity,
    super.isLayer = false,
    super.theme,
  });

  @override
  DrawCallback? get draw => _draw;

  void _draw(
    ui.Canvas canvas,
    ui.Offset offset,
    Layout layout,
    ThemeData theme,
  ) {
    if (image == null) return;

    canvas.save();
    // Circular clipping path
    final clipPath = ui.Path()..addOval(offset & layout.size);
    canvas.clipPath(clipPath);

    final src = ui.Rect.fromLTWH(
      0,
      0,
      image!.width.toDouble(),
      image!.height.toDouble(),
    );
    final dst = offset & layout.size;

    canvas.drawImageRect(
      image!,
      src,
      dst,
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
    canvas.restore();
  }

  @override
  CircularImageLayout copyWith({
    ui.Size? size,
    ui.Offset? offset,
    List<Layout>? children,
    LayoutData? data,
    DrawCallback? draw,
    Matrix4? transform,
    double? opacity,
    bool? isLayer,
    ThemeData? theme,
  }) {
    return CircularImageLayout(
      size: size ?? this.size,
      image: image,
      offset: offset ?? this.offset,
      children: children ?? this.children,
      data: data ?? this.data,
      transform: transform ?? this.transform,
      opacity: opacity ?? this.opacity,
      isLayer: isLayer ?? this.isLayer,
      theme: theme ?? this.theme,
    );
  }

  @override
  bool operator ==(Object other) =>
      super == other &&
      other is CircularImageLayout &&
      image == other.image;

  @override
  int get hashCode => Object.hash(super.hashCode, image);
}

class PretextDropCapView extends StatelessWidget {
  const PretextDropCapView({super.key});

  @override
  Component? build() {
    final theme = useContext(themeContext);

    const double lineHeight = 48.0;
    const double circleCenterY = 210.0;
    const double circleRadius = 200.0;
    const double circleLeft = 16.0;
    const double circleCenterX = circleLeft + circleRadius; // 216.0
    const double dropCapX = 430.0;

    final List<Component> children = [
      // 1. The Circular Image itself
      const Positioned(
        left: circleLeft,
        top: 10,
        width: 400,
        height: 400,
        child: CircularImage(
          source: 'assets/images/princess_and_pond.png',
          size: 400,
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

    // 3. Generate the stair-stepped exclusion zone slices
    for (int i = 0; i < 16; i++) {
      final yTop = 10.0 + i * lineHeight;
      final yMid = yTop + lineHeight / 2;

      double wCircle = 0.0;
      final dy = yMid - circleCenterY;
      if (dy.abs() < circleRadius) {
        final dx = math.sqrt(circleRadius * circleRadius - dy * dy);
        wCircle = circleCenterX + dx + 14.0; // padding of 14px from circle
      }

      double exclusionWidth = 0.0;
      if (i < 3) {
        // Drop cap spans 3 lines. Text starts to the right of B.
        final dropCapRight = dropCapX + 90.0;
        exclusionWidth = math.max(wCircle, dropCapRight) + 14.0;
      } else {
        exclusionWidth = wCircle;
      }

      if (exclusionWidth > 0.0) {
        children.add(
          Positioned(
            left: 0,
            top: yTop,
            width: exclusionWidth,
            height: lineHeight,
            child: const SizedBox(),
          ),
        );
      }
    }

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
              measure: (children) => DragonLayout(
                size: bounds.size,
                path: path,
                bounds: bounds,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DragonLayout extends Layout {
  final ui.Path path;
  final ui.Rect bounds;

  const DragonLayout({
    required super.size,
    required this.path,
    required this.bounds,
    super.offset,
    super.children,
    super.data,
    super.transform,
    super.opacity,
    super.isLayer = false,
    super.theme,
  });

  @override
  DrawCallback? get draw => _draw;

  void _draw(
    ui.Canvas canvas,
    ui.Offset offset,
    Layout layout,
    ThemeData theme,
  ) {
    canvas.drawPath(
      path.shift(offset - bounds.topLeft),
      ui.Paint()
        ..color =
            theme.resolve(ThemeColor.accent).withValues(alpha: 0.3),
    );
  }

  @override
  DragonLayout copyWith({
    ui.Size? size,
    ui.Offset? offset,
    List<Layout>? children,
    LayoutData? data,
    DrawCallback? draw,
    Matrix4? transform,
    double? opacity,
    bool? isLayer,
    ThemeData? theme,
  }) {
    return DragonLayout(
      size: size ?? this.size,
      path: path,
      bounds: bounds,
      offset: offset ?? this.offset,
      children: children ?? this.children,
      data: data ?? this.data,
      transform: transform ?? this.transform,
      opacity: opacity ?? this.opacity,
      isLayer: isLayer ?? this.isLayer,
      theme: theme ?? this.theme,
    );
  }

  @override
  bool operator ==(Object other) =>
      super == other &&
      other is DragonLayout &&
      path == other.path &&
      bounds == other.bounds;

  @override
  int get hashCode => Object.hash(super.hashCode, path, bounds);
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
