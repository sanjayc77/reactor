import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import 'package:itshover/itshover.dart';

/// Scenario: Testing fundamental layout primitives (Stack, Flex, Padding, Align).
class LayoutBasicsView extends StatelessWidget {
  const LayoutBasicsView({super.key});

  @override
  Component? build() {
    return DecoratedBox(
      decoration: BoxDecoration(color: ThemeColor.background),
      child: Padding(
        padding: EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Header
            DecoratedBox(
              decoration: BoxDecoration(
                color: ThemeColor.primary,
                borderRadius: BorderRadius.all(8.0),
              ),
              child: SizedBox(
                height: 60,
                child: Center(
                  child: Text(
                    'LAYOUT BASICS',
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

            // Animated Icons Row
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                ItshoverIcon(
                  animatedIconRegistry['lock-icon']!,
                  size: 32.0,
                  color: ThemeColor.onSurface,
                ),
                const SizedBox(width: 24.0),
                ItshoverIcon(
                  animatedIconRegistry['trash-icon']!,
                  size: 32.0,
                  color: ThemeColor.onSurface,
                ),
                const SizedBox(width: 24.0),
                ItshoverIcon(
                  animatedIconRegistry['rocket-icon']!,
                  size: 32.0,
                  color: ThemeColor.onSurface,
                ),
                const SizedBox(width: 24.0),
                ItshoverIcon(
                  animatedIconRegistry['gamepad-icon']!,
                  size: 32.0,
                  color: ThemeColor.onSurface,
                ),
                const SizedBox(width: 24.0),
                ItshoverIcon(
                  animatedIconRegistry['brain-circuit-icon']!,
                  size: 32.0,
                  color: ThemeColor.onSurface,
                ),
                const SizedBox(width: 24.0),
                ItshoverIcon(
                  animatedIconRegistry['flame-icon']!,
                  size: 32.0,
                  color: ThemeColor.onSurface,
                ),
                const SizedBox(width: 24.0),
                ItshoverIcon(
                  animatedIconRegistry['wifi-icon']!,
                  size: 32.0,
                  color: ThemeColor.onSurface,
                ),
                const SizedBox(width: 24.0),
                ItshoverIcon(
                  animatedIconRegistry['refresh-icon']!,
                  size: 32.0,
                  color: ThemeColor.onSurface,
                  trigger: ItshoverTrigger.tap,
                ),
                const SizedBox(width: 24.0),
                ItshoverIcon(
                  animatedIconRegistry['checked-icon']!,
                  size: 32.0,
                  color: ThemeColor.onSurface,
                  trigger: ItshoverTrigger.tap,
                ),
                const SizedBox(width: 24.0),
                ItshoverIcon(
                  animatedIconRegistry['volume-2-icon']!,
                  size: 32.0,
                  color: ThemeColor.onSurface,
                  trigger: ItshoverTrigger.tap,
                ),
              ],
            ),

            // Mixed Layouts
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                const _HoverBox(),
                Stack(
                  children: [
                    const _Box(color: ui.Color(0xFF5555FF), size: 120),
                    const Positioned(top: 20, left: 20, child: _PressBox()),
                  ],
                ),
                const _CycleBox(),
              ],
            ),

            // Alignment Grid
            SizedBox(
              height: 200,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: ThemeColor.surface,
                  border: Border.all(color: ThemeColor.onSurface, width: 2.0),
                ),
                child: Stack(
                  children: [
                    Align(
                      alignment: Alignment.topLeft,
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Text(
                          'TL',
                          style: TextStyle(color: ThemeColor.onSurface),
                        ),
                      ),
                    ),
                    const Align(
                      alignment: Alignment.center,
                      child: Text(
                        'CENTER',
                        style: TextStyle(color: ThemeColor.onSurface),
                      ),
                    ),
                    Align(
                      alignment: Alignment.bottomRight,
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Text(
                          'BR',
                          style: TextStyle(color: ThemeColor.onSurface),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20.0),

            // Responsive Card using stylesheet & hooks
            const _ResponsiveCard(),
          ],
        ),
      ),
    );
  }
}

class _Box extends StatelessWidget {
  final ui.Color color;
  final double size;

  const _Box({required this.color, required this.size});

  @override
  Component? build() {
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.all(4.0),
          boxShadow: const [
            BoxShadow(
              color: ui.Color(0x44000000),
              offset: ui.Offset(0, 4),
              blurRadius: 8,
            ),
          ],
        ),
      ),
    );
  }
}

class _HoverBox extends Component {
  const _HoverBox();

  @override
  Iterable<Component>? render() {
    final isHovered = useHovered();
    final (hoverOffset, setHoverOffset) = useState<ui.Offset?>(null);

    useEffect(() {
      if (!isHovered) {
        setHoverOffset(null);
      }
      return null;
    }, [isHovered]);

    return [
      GestureDetector(
        onPointerHover: (event) {
          setHoverOffset(event.localPosition);
        },
        child: Motion(
          initial: const .rotateZ(0.0),
          animate: .rotateZ(isHovered ? 2.0 * math.pi : 0.0),
          loop: isHovered,
          transition: isHovered
              ? Transition(duration: 2.seconds, easing: .linear)
              : Transition(duration: 500.ms, easing: .cubicOut),
          child: _Box(
            color: isHovered
                ? const ui.Color(0xFFFF8888)
                : const ui.Color(0xFFFF5555),
            size: 100,
          ),
        ),
      ),
      if (isHovered && hoverOffset != null)
        Overlay(
          position: .relative(
            localOffset: hoverOffset,
            overlayAlignment: .topLeft,
            offset: const ui.Offset(12, 12),
          ),
          child: const IgnorePointer(child: _TooltipCard()),
        ),
    ];
  }
}

class _TooltipCard extends StatelessWidget {
  const _TooltipCard();

  @override
  Component? build() {
    return const RepaintBoundary(
      child: Align(
        widthFactor: 1.0,
        heightFactor: 1.0,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: ui.Color(0xFFFFFDE7),
            borderRadius: BorderRadius.all(6.0),
            boxShadow: [
              BoxShadow(
                color: ui.Color(0x33000000),
                offset: ui.Offset(0, 2),
                blurRadius: 4,
              ),
            ],
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
            child: Text(
              'tooltip',
              style: TextStyle(color: ui.Color(0xFF000000), fontSize: 12.0),
            ),
          ),
        ),
      ),
    );
  }
}

class _PressBox extends Component {
  const _PressBox();

  @override
  Iterable<Component>? render() {
    final pressed = usePressed();
    final (showOverlay, setShowOverlay) = useState(false);

    return [
      GestureDetector(
        onTap: () {
          setShowOverlay(!showOverlay);
        },
        child: _Box(
          color: pressed
              ? const ui.Color(0xFFFFCC00)
              : const ui.Color(0xFFFFFFFF),
          size: 40,
        ),
      ),
      if (showOverlay)
        Overlay(
          child: GestureDetector(
            onTap: () => setShowOverlay(false),
            child: const _OverlayCard(),
          ),
        ),
    ];
  }
}

class _OverlayCard extends StatelessWidget {
  const _OverlayCard();

  @override
  Component? build() {
    return Center(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: ui.Color(0xEE111111),
          borderRadius: BorderRadius.all(12.0),
          boxShadow: [
            BoxShadow(
              color: ui.Color(0x88000000),
              offset: ui.Offset(0, 8),
              blurRadius: 16,
            ),
          ],
        ),
        child: SizedBox(
          width: 180,
          height: 100,
          child: Center(
            child: Text(
              'OVERLAY ACTIVE\n(Tap to dismiss)',
              style: TextStyle(
                color: const ui.Color(0xFFFFFFFF),
                fontSize: 14.0,
                height: 1.5,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CycleBox extends Component {
  const _CycleBox();

  @override
  Iterable<Component>? render() {
    final (index, setIndex) = useState(0);
    final (showDropdown, setShowDropdown) = useState(false);
    final colors = const [
      ui.Color(0xFF55FF55),
      ui.Color(0xFF00FFFF),
      ui.Color(0xFFFF00FF),
    ];

    return [
      GestureDetector(
        onTap: () {
          setIndex((index + 1) % colors.length);
          setShowDropdown(!showDropdown);
        },
        child: _Box(color: colors[index], size: 80),
      ),
      if (showDropdown) ...[
        Overlay(
          child: GestureDetector(
            onTap: () => setShowDropdown(false),
            child: const SizedBox.expand(),
          ),
        ),
        Overlay(
          position: const .anchored(
            anchorAlignment: .center,
            overlayAlignment: .topLeft,
            collisionBehavior: CollisionBehavior.flipFit,
          ),
          child: GestureDetector(
            onTap: () => setShowDropdown(false),
            child: const _DropdownCard(),
          ),
        ),
      ],
    ];
  }
}

class _DropdownCard extends StatelessWidget {
  const _DropdownCard();

  @override
  Component? build() {
    return const Align(
      widthFactor: 1.0,
      heightFactor: 1.0,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: ui.Color(0xFFFFFFFF),
          borderRadius: BorderRadius.all(8.0),
          boxShadow: [
            BoxShadow(
              color: ui.Color(0x44000000),
              offset: ui.Offset(0, 4),
              blurRadius: 8,
            ),
          ],
        ),
        child: SizedBox(
          width: 130,
          height: 60,
          child: Center(
            child: Text(
              'Dropdown Content\n(Tap to dismiss)',
              style: TextStyle(
                color: ui.Color(0xFF000000),
                fontSize: 12.0,
                height: 1.4,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum ResponsiveCardStyle { card }

class ResponsiveCardSheet extends StyleSheet {
  final Breakpoint breakpoint;

  const ResponsiveCardSheet(this.breakpoint);

  @override
  Style getStyle(Object selector) {
    if (selector != ResponsiveCardStyle.card) return const Style();
    switch (breakpoint) {
      case Breakpoint.xs:
        return const Style(
          tags: [
            Tag(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: ui.Color(0xFFE57373), // Red
              borderRadius: 8.0,
              textStyle: TextStyle(
                color: ui.Color(0xFFFFFFFF),
                fontSize: 12,
                fontWeight: ui.FontWeight.bold,
              ),
            ),
          ],
        );
      case Breakpoint.sm:
      case Breakpoint.md:
        return const Style(
          tags: [
            Tag(
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              color: ui.Color(0xFF64B5F6), // Blue
              borderRadius: 12.0,
              textStyle: TextStyle(
                color: ui.Color(0xFFFFFFFF),
                fontSize: 14,
                fontWeight: ui.FontWeight.bold,
              ),
            ),
          ],
        );
      case Breakpoint.lg:
      case Breakpoint.xl:
        return const Style(
          tags: [
            Tag(
              padding: EdgeInsets.symmetric(horizontal: 32, vertical: 20),
              color: ui.Color(0xFF81C784), // Green
              borderRadius: 16.0,
              textStyle: TextStyle(
                color: ui.Color(0xFFFFFFFF),
                fontSize: 16,
                fontWeight: ui.FontWeight.bold,
              ),
            ),
          ],
        );
    }
  }
}

class _ResponsiveCard extends StatelessWidget {
  const _ResponsiveCard();

  @override
  Component? build() {
    final mediaQuery = useMediaQuery();
    final breakpoint = useBreakpoint();
    final sheet = ResponsiveCardSheet(breakpoint);

    final bpName = useBreakpointValue(
      xs: 'Extra Small (Phone)',
      sm: 'Small (Tablet)',
      md: 'Medium (Landscape Tablet)',
      lg: 'Large (Desktop)',
    );

    return ContextProvider<StyleSheet?>(
      context: styleSheetContext,
      value: sheet,
      child: Button(
        styles: const Style(classes: [ResponsiveCardStyle.card]),
        label:
            'Breakpoint: $bpName (${mediaQuery.width.toStringAsFixed(0)}x${mediaQuery.height.toStringAsFixed(0)})',
        onPressed: () {},
      ),
    );
  }
}
