import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import 'package:itshover/itshover.dart';

enum LayoutBasicsStyle {
  root,
  header,
  headerText,
  staticBox,
  hoverBox,
  pressBox,
  cycleBox,
  alignmentGrid,
  alignmentLabel,
  tooltipCard,
  overlayCard,
  dropdownCard,
}

enum BoxState { hovered, pressed }

enum CycleState { state0, state1, state2 }

class LayoutBasicsSheet extends StyleSheet {
  LayoutBasicsSheet()
    : super({
        .style(LayoutBasicsStyle.root): .custom()
            .background(ThemeColor.background)
            .padding(const EdgeInsets.all(20.0)),
        .style(LayoutBasicsStyle.header): .custom()
            .background(ThemeColor.primary)
            .borderRadius(8.0)
            .size(height: 60.0)
            .textStyle(
              const TextStyle(
                color: ThemeColor.onPrimary,
                letterSpacing: 4.0,
                fontSize: 24.0,
                fontWeight: ui.FontWeight.bold,
              ),
            ),
        .style(LayoutBasicsStyle.staticBox): .custom()
            .background(const ui.Color(0xFF5555FF))
            .size(width: 120.0, height: 120.0)
            .borderRadius(4.0)
            .boxShadow(const [
              BoxShadow(
                color: ui.Color(0x44000000),
                offset: ui.Offset(0, 4),
                blurRadius: 8,
              ),
            ]),
        .style(LayoutBasicsStyle.hoverBox): .custom()
            .background(const ui.Color(0xFFFF5555))
            .size(width: 100.0, height: 100.0)
            .borderRadius(4.0)
            .boxShadow(const [
              BoxShadow(
                color: ui.Color(0x44000000),
                offset: ui.Offset(0, 4),
                blurRadius: 8,
              ),
            ]),
        Selector.style(LayoutBasicsStyle.hoverBox) &
            Selector.style(BoxState.hovered): .custom().background(
          const ui.Color(0xFFFF8888),
        ),
        .style(LayoutBasicsStyle.pressBox): .custom()
            .background(const ui.Color(0xFFFFFFFF))
            .size(width: 40.0, height: 40.0)
            .borderRadius(4.0)
            .boxShadow(const [
              BoxShadow(
                color: ui.Color(0x44000000),
                offset: ui.Offset(0, 4),
                blurRadius: 8,
              ),
            ]),
        Selector.style(LayoutBasicsStyle.pressBox) &
            Selector.style(BoxState.pressed): .custom().background(
          const ui.Color(0xFFFFCC00),
        ),
        .style(LayoutBasicsStyle.cycleBox): .custom()
            .size(width: 80.0, height: 80.0)
            .borderRadius(4.0)
            .boxShadow(const [
              BoxShadow(
                color: ui.Color(0x44000000),
                offset: ui.Offset(0, 4),
                blurRadius: 8,
              ),
            ]),
        Selector.style(LayoutBasicsStyle.cycleBox) &
            Selector.style(CycleState.state0): .custom().background(
          const ui.Color(0xFF55FF55),
        ),
        Selector.style(LayoutBasicsStyle.cycleBox) &
            Selector.style(CycleState.state1): .custom().background(
          const ui.Color(0xFF00FFFF),
        ),
        Selector.style(LayoutBasicsStyle.cycleBox) &
            Selector.style(CycleState.state2): .custom().background(
          const ui.Color(0xFFFF00FF),
        ),
        .style(LayoutBasicsStyle.alignmentGrid): .custom()
            .background(ThemeColor.surface)
            .border(color: ThemeColor.onSurface, width: 2.0)
            .size(height: 200.0),
        .style(LayoutBasicsStyle.alignmentLabel): .custom().textStyle(
          const TextStyle(color: ThemeColor.onSurface),
        ),
        .style(Alignment.topLeft): .custom()
            .align(Alignment.topLeft)
            .padding(const EdgeInsets.all(10.0)),
        .style(Alignment.center): .custom()
            .align(Alignment.center),
        .style(Alignment.bottomRight): .custom()
            .align(Alignment.bottomRight)
            .padding(const EdgeInsets.all(10.0)),
        .style(LayoutBasicsStyle.tooltipCard): .custom()
            .background(const ui.Color(0xFFFFFDE7))
            .borderRadius(6.0)
            .padding(const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0))
            .textStyle(
              const TextStyle(color: ui.Color(0xFF000000), fontSize: 12.0),
            )
            .boxShadow(const [
              BoxShadow(
                color: ui.Color(0x33000000),
                offset: ui.Offset(0, 2),
                blurRadius: 4,
              ),
            ]),
        .style(LayoutBasicsStyle.overlayCard): .custom()
            .background(const ui.Color(0xEE111111))
            .borderRadius(12.0)
            .size(width: 180.0, height: 100.0)
            .textStyle(
              const TextStyle(
                color: ui.Color(0xFFFFFFFF),
                fontSize: 14.0,
                height: 1.5,
              ),
            )
            .boxShadow(const [
              BoxShadow(
                color: ui.Color(0x88000000),
                offset: ui.Offset(0, 8),
                blurRadius: 16,
              ),
            ]),
        .style(LayoutBasicsStyle.dropdownCard): .custom()
            .background(const ui.Color(0xFFFFFFFF))
            .borderRadius(8.0)
            .size(width: 130.0, height: 60.0)
            .textStyle(
              const TextStyle(
                color: ui.Color(0xFF000000),
                fontSize: 12.0,
                height: 1.4,
              ),
            )
            .boxShadow(const [
              BoxShadow(
                color: ui.Color(0x44000000),
                offset: ui.Offset(0, 4),
                blurRadius: 8,
              ),
            ]),
      });
}

/// Scenario: Testing fundamental layout primitives (Stack, Flex, Padding, Align).
class LayoutBasicsView extends StatelessWidget {
  const LayoutBasicsView({super.key});

  @override
  Component? build() {
    final sheet = LayoutBasicsSheet();

    return ContextProvider<StyleSheet?>(
      context: styleSheetContext,
      value: sheet,
      child: Box(
        classes: const [LayoutBasicsStyle.root],
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Header
            Box(
              classes: const [LayoutBasicsStyle.header],
              child: const Center(child: Text('LAYOUT BASICS')),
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
                    const Box(classes: [LayoutBasicsStyle.staticBox]),
                    const Positioned(top: 20, left: 20, child: _PressBox()),
                  ],
                ),
                const _CycleBox(),
              ],
            ),

            // Alignment Grid
            Box(
              classes: const [LayoutBasicsStyle.alignmentGrid],
              child: const Stack(
                children: [
                  Box(
                    classes: [
                      LayoutBasicsStyle.alignmentLabel,
                      Alignment.topLeft,
                    ],
                    child: Text('TL'),
                  ),
                  Box(
                    classes: [
                      LayoutBasicsStyle.alignmentLabel,
                      Alignment.center,
                    ],
                    child: Text('CENTER'),
                  ),
                  Box(
                    classes: [
                      LayoutBasicsStyle.alignmentLabel,
                      Alignment.bottomRight,
                    ],
                    child: Text('BR'),
                  ),
                ],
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
          child: Box(
            classes: [
              LayoutBasicsStyle.hoverBox,
              if (isHovered) BoxState.hovered,
            ],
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
    final sheet = LayoutBasicsSheet();
    return ContextProvider<StyleSheet?>(
      context: styleSheetContext,
      value: sheet,
      child: const RepaintBoundary(
        child: Align(
          widthFactor: 1.0,
          heightFactor: 1.0,
          child: Box(
            classes: [LayoutBasicsStyle.tooltipCard],
            child: Text('tooltip'),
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
        child: Box(
          classes: [LayoutBasicsStyle.pressBox, if (pressed) BoxState.pressed],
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
    final sheet = LayoutBasicsSheet();
    return ContextProvider<StyleSheet?>(
      context: styleSheetContext,
      value: sheet,
      child: const Center(
        child: Box(
          classes: [LayoutBasicsStyle.overlayCard],
          child: Center(child: Text('OVERLAY ACTIVE\n(Tap to dismiss)')),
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

    return [
      GestureDetector(
        onTap: () {
          setIndex((index + 1) % 3);
          setShowDropdown(!showDropdown);
        },
        child: Box(
          classes: [
            LayoutBasicsStyle.cycleBox,
            if (index == 0) CycleState.state0,
            if (index == 1) CycleState.state1,
            if (index == 2) CycleState.state2,
          ],
        ),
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
    final sheet = LayoutBasicsSheet();
    return ContextProvider<StyleSheet?>(
      context: styleSheetContext,
      value: sheet,
      child: const Align(
        widthFactor: 1.0,
        heightFactor: 1.0,
        child: Box(
          classes: [LayoutBasicsStyle.dropdownCard],
          child: Center(child: Text('Dropdown Content\n(Tap to dismiss)')),
        ),
      ),
    );
  }
}

enum ResponsiveCardStyle { card }

class ResponsiveCardSheet extends StyleSheet {
  ResponsiveCardSheet(Breakpoint breakpoint)
    : super({
        .style(ResponsiveCardStyle.card): switch (breakpoint) {
          Breakpoint.xs =>
            .custom()
                .padding(
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                )
                .background(const ui.Color(0xFFE57373))
                .borderRadius(8.0)
                .textStyle(
                  const TextStyle(
                    color: ui.Color(0xFFFFFFFF),
                    fontSize: 12,
                    fontWeight: ui.FontWeight.bold,
                  ),
                ),
          Breakpoint.sm || Breakpoint.md =>
            .custom()
                .padding(
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                )
                .background(const ui.Color(0xFF64B5F6))
                .borderRadius(12.0)
                .textStyle(
                  const TextStyle(
                    color: ui.Color(0xFFFFFFFF),
                    fontSize: 14,
                    fontWeight: ui.FontWeight.bold,
                  ),
                ),
          Breakpoint.lg || Breakpoint.xl =>
            .custom()
                .padding(
                  const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
                )
                .background(const ui.Color(0xFF81C784))
                .borderRadius(16.0)
                .textStyle(
                  const TextStyle(
                    color: ui.Color(0xFFFFFFFF),
                    fontSize: 16,
                    fontWeight: ui.FontWeight.bold,
                  ),
                ),
        },
      });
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
        classes: const [ResponsiveCardStyle.card],
        label:
            'Breakpoint: $bpName (${mediaQuery.width.toStringAsFixed(0)}x${mediaQuery.height.toStringAsFixed(0)})',
        onPressed: () {},
      ),
    );
  }
}
