import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_svg/reactor_svg.dart';
import 'package:vector_graphics_compiler/vector_graphics_compiler.dart';

void main() {
  render(const SvgShowcaseApp());
}

class SvgShowcaseApp extends StatelessWidget {
  const SvgShowcaseApp({super.key});

  @override
  Component? build() {
    return Theme(
      data: ThemeData.light(),
      child: const SvgShowcaseView(),
    );
  }
}

class SvgShowcaseView extends StatelessWidget {
  const SvgShowcaseView({super.key});

  @override
  Component? build() {
    // 1. A raw SVG string to display.
    const rawSvgStr = '''
<svg width="100" height="100" viewBox="0 0 100 100">
  <rect x="10" y="10" width="80" height="80" rx="15" fill="#5E6AD2" />
  <circle cx="50" cy="50" r="25" fill="#FF6B3D" />
</svg>
''';

    // 2. An SVG representing a star contour.
    const starSvg = '''
<svg width="100" height="100" viewBox="0 0 100 100">
  <polygon points="50,5 64,36 98,36 70,57 81,91 50,70 19,91 30,57 2,36 36,36" fill="#FFFFFF" />
</svg>
''';

    // 3. An SVG containing text elements to test SVG Text rendering.
    const textSvg = '''
<svg width="100" height="100" viewBox="0 0 100 100">
  <text x="10" y="45" font-family="sans-serif" font-size="22" fill="#FF5555">SVG</text>
  <text x="10" y="85" font-family="sans-serif" font-size="22" fill="#5555FF" font-weight="bold">TEXT</text>
</svg>
''';

    return DecoratedBox(
      decoration: BoxDecoration(color: ThemeColor.background),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Header
            DecoratedBox(
              decoration: BoxDecoration(
                color: ThemeColor.primary,
                borderRadius: const BorderRadius.all(8.0),
              ),
              child: SizedBox(
                height: 60,
                child: Center(
                  child: Text(
                    'SVG SHOWCASE',
                    style: TextStyle(
                      color: ThemeColor.onPrimary,
                      letterSpacing: 4.0,
                      fontSize: 24.0,
                      fontWeight: ui.FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),

            // Showcase Grid
            Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // 1. Raw SvgPicture
                  Column(
                    children: [
                      const SvgPicture(
                        rawSvgStr,
                        width: 120,
                        height: 120,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Raw SvgPicture',
                        style: TextStyle(
                            color: ThemeColor.onBackground, fontSize: 12),
                      ),
                    ],
                  ),

                  // 2. Tinted SvgPicture
                  Column(
                    children: [
                      SvgPicture(
                        rawSvgStr,
                        width: 120,
                        height: 120,
                        fit: BoxFit.contain,
                        color: const ui.Color(0xFF55FF55),
                        colorBlendMode: ui.BlendMode.srcIn,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Tinted SVG',
                        style: TextStyle(
                            color: ThemeColor.onBackground, fontSize: 12),
                      ),
                    ],
                  ),

                  // 3. Extracted Contour Path Viewer
                  Column(
                    children: [
                      const SvgContourViewer(
                        svgString: starSvg,
                        size: 120,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Extracted Path Outline',
                        style: TextStyle(
                            color: ThemeColor.onBackground, fontSize: 12),
                      ),
                    ],
                  ),

                  // 4. Compiled Asset (Tiger)
                  Column(
                    children: [
                      const SvgPicture(
                        'assets/tiger.vg',
                        width: 120,
                        height: 120,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Compiled Asset (Tiger)',
                        style: TextStyle(
                            color: ThemeColor.onBackground, fontSize: 12),
                      ),
                    ],
                  ),

                  // 5. SVG Text Rendering
                  Column(
                    children: [
                      const SvgPicture(
                        textSvg,
                        width: 120,
                        height: 120,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'SVG Text Rendering',
                        style: TextStyle(
                            color: ThemeColor.onBackground, fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Footer / Description
            SizedBox(
              height: 80,
              child: Center(
                child: Text(
                  'High-performance vector graphics compiled & rendered reactively on Reactor UI.',
                  style: TextStyle(
                    color: ThemeColor.onSurface,
                    fontSize: 14.0,
                    fontStyle: ui.FontStyle.italic,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A custom component that extracts the contours of an SVG as a [ui.Path]
/// using [extractVectorPath] and draws its outline on a canvas.
class SvgContourViewer extends Component {
  final String svgString;
  final double size;

  const SvgContourViewer({
    super.key,
    required this.svgString,
    required this.size,
  });

  @override
  Iterable<Component>? render() {
    final path = useMemo(() {
      // 1. Compile SVG to bytes.
      final bytes = encodeSvg(
        xml: svgString,
        debugName: 'contour_test',
        enableMaskingOptimizer: false,
        enableClippingOptimizer: false,
        enableOverdrawOptimizer: false,
      );
      // 2. Extract merged contours path.
      return extractVectorPath(bytes);
    }, [svgString]);

    return Render(
      constraints: BoxConstraints.tight(ui.Size(size, size)),
      measure: (_) => ContourLayout(
        size: ui.Size(size, size),
        path: path,
      ),
    );
  }
}

class ContourLayout extends Layout {
  final ui.Path path;

  const ContourLayout({
    required super.size,
    required this.path,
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
    canvas.save();
    canvas.translate(offset.dx, offset.dy);

    final paint = ui.Paint()
      ..color = const ui.Color(0xFFFFB4AB)
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 3.0;

    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  ContourLayout copyWith({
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
    return ContourLayout(
      size: size ?? this.size,
      path: path,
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
      super == other && other is ContourLayout && path == other.path;

  @override
  int get hashCode => Object.hash(super.hashCode, path);
}
