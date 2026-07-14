import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import 'package:itshover/itshover.dart';

// ── Layout class tokens ────────────────────────────────────────────────────
const lbRoot = StyleClass('lb-root');
const lbHeader = StyleClass('lb-header');
const lbStaticBox = StyleClass('lb-staticBox');
const lbHoverBox = StyleClass('lb-hoverBox');
const lbPressBox = StyleClass('lb-pressBox');
const lbCycleBox = StyleClass('lb-cycleBox');
const lbAlignGrid = StyleClass('lb-alignmentGrid');
const lbAlignLabel = StyleClass('lb-alignmentLabel');
const lbTooltipCard = StyleClass('lb-tooltipCard');
const lbOverlayCard = StyleClass('lb-overlayCard');
const lbDropdownCard = StyleClass('lb-dropdownCard');

// ── Interaction state tokens ───────────────────────────────────────────────
const boxHovered = StyleClass('box', pseudo: 'hovered');
const boxPressed = StyleClass('box', pseudo: 'pressed');

// ── Cycle state tokens ─────────────────────────────────────────────────────
const cycleState0 = StyleClass('cycle', pseudo: 'state0');
const cycleState1 = StyleClass('cycle', pseudo: 'state1');
const cycleState2 = StyleClass('cycle', pseudo: 'state2');

// ── Alignment tokens (wrap existing Alignment constants as StyleClass) ─────
const classAlignTopLeft = StyleClass(Alignment.topLeft);
const classAlignCenter = StyleClass(Alignment.center);
const classAlignBottomRight = StyleClass(Alignment.bottomRight);

class LayoutBasicsSheet extends StyleSheet {
  LayoutBasicsSheet()
    : super({
        lbRoot: const Style(
          background: ThemeColor.background,
          padding: EdgeInsets.all(20.0),
        ),
        lbHeader: const Style(
          background: ThemeColor.primary,
          borderRadius: 8.0,
          height: 60.0,
          textStyle: TextStyle(
            color: ThemeColor.onPrimary,
            letterSpacing: 4.0,
            fontSize: 24.0,
            fontWeight: ui.FontWeight.bold,
          ),
        ),
        lbStaticBox: const Style(
          background: ui.Color(0xFF5555FF),
          width: 120.0,
          height: 120.0,
          borderRadius: 4.0,
          boxShadow: [
            BoxShadow(
              color: ui.Color(0x44000000),
              offset: ui.Offset(0, 4),
              blurRadius: 8,
            ),
          ],
        ),
        lbHoverBox: const Style(
          background: ui.Color(0xFFFF5555),
          width: 100.0,
          height: 100.0,
          borderRadius: 4.0,
          boxShadow: [
            BoxShadow(
              color: ui.Color(0x44000000),
              offset: ui.Offset(0, 4),
              blurRadius: 8,
            ),
          ],
        ),
        lbHoverBox & boxHovered: const Style(background: ui.Color(0xFFFF8888)),
        lbPressBox: const Style(
          background: ui.Color(0xFFFFFFFF),
          width: 40.0,
          height: 40.0,
          borderRadius: 4.0,
          boxShadow: [
            BoxShadow(
              color: ui.Color(0x44000000),
              offset: ui.Offset(0, 4),
              blurRadius: 8,
            ),
          ],
        ),
        lbPressBox & boxPressed: const Style(background: ui.Color(0xFFFFCC00)),
        lbCycleBox: const Style(
          width: 80.0,
          height: 80.0,
          borderRadius: 4.0,
          boxShadow: [
            BoxShadow(
              color: ui.Color(0x44000000),
              offset: ui.Offset(0, 4),
              blurRadius: 8,
            ),
          ],
        ),
        lbCycleBox & cycleState0: const Style(background: ui.Color(0xFF55FF55)),
        lbCycleBox & cycleState1: const Style(background: ui.Color(0xFF00FFFF)),
        lbCycleBox & cycleState2: const Style(background: ui.Color(0xFFFF00FF)),
        lbAlignGrid: const Style(
          background: ThemeColor.surface,
          border: Border(
            top: BorderSide(color: ThemeColor.onSurface, width: 2.0),
            right: BorderSide(color: ThemeColor.onSurface, width: 2.0),
            bottom: BorderSide(color: ThemeColor.onSurface, width: 2.0),
            left: BorderSide(color: ThemeColor.onSurface, width: 2.0),
          ),
          height: 200.0,
        ),
        lbAlignLabel: const Style(
          textStyle: TextStyle(color: ThemeColor.onSurface),
        ),
        classAlignTopLeft: const Style(
          align: Alignment.topLeft,
          padding: EdgeInsets.all(10.0),
        ),
        classAlignCenter: const Style(align: Alignment.center),
        classAlignBottomRight: const Style(
          align: Alignment.bottomRight,
          padding: EdgeInsets.all(10.0),
        ),
        lbTooltipCard: const Style(
          background: ui.Color(0xFFFFFDE7),
          borderRadius: 6.0,
          padding: EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
          textStyle: TextStyle(color: ui.Color(0xFF000000), fontSize: 12.0),
          boxShadow: [
            BoxShadow(
              color: ui.Color(0x33000000),
              offset: ui.Offset(0, 2),
              blurRadius: 4,
            ),
          ],
        ),
        lbOverlayCard: const Style(
          background: ui.Color(0xEE111111),
          borderRadius: 12.0,
          width: 180.0,
          height: 100.0,
          textStyle: TextStyle(
            color: ui.Color(0xFFFFFFFF),
            fontSize: 14.0,
            height: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: ui.Color(0x88000000),
              offset: ui.Offset(0, 8),
              blurRadius: 16,
            ),
          ],
        ),
        lbDropdownCard: const Style(
          background: ui.Color(0xFFFFFFFF),
          borderRadius: 8.0,
          width: 130.0,
          height: 60.0,
          textStyle: TextStyle(
            color: ui.Color(0xFF000000),
            fontSize: 12.0,
            height: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: ui.Color(0x44000000),
              offset: ui.Offset(0, 4),
              blurRadius: 8,
            ),
          ],
        ),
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
        classes: const [lbRoot],
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Header
            Box(
              classes: const [lbHeader],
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
                    const Box(classes: [lbStaticBox]),
                    const Positioned(top: 20, left: 20, child: _PressBox()),
                  ],
                ),
                const _CycleBox(),
              ],
            ),

            // Alignment Grid
            Box(
              classes: const [lbAlignGrid],
              child: const Stack(
                children: [
                  Box(
                    classes: [lbAlignLabel, classAlignTopLeft],
                    child: Text('TL'),
                  ),
                  Box(
                    classes: [lbAlignLabel, classAlignCenter],
                    child: Text('CENTER'),
                  ),
                  Box(
                    classes: [lbAlignLabel, classAlignBottomRight],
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
          child: Box(classes: [lbHoverBox, if (isHovered) boxHovered]),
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
          child: Box(classes: [lbTooltipCard], child: Text('tooltip')),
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
        child: Box(classes: [lbPressBox, if (pressed) boxPressed]),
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
          classes: [lbOverlayCard],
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
            lbCycleBox,
            if (index == 0) cycleState0,
            if (index == 1) cycleState1,
            if (index == 2) cycleState2,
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
          classes: [lbDropdownCard],
          child: Center(child: Text('Dropdown Content\n(Tap to dismiss)')),
        ),
      ),
    );
  }
}

// ── Responsive card token ─────────────────────────────────────────────────
const rcCard = StyleClass('rc-card');

class ResponsiveCardSheet extends StyleSheet {
  ResponsiveCardSheet(Breakpoint breakpoint)
    : super({
        rcCard: switch (breakpoint) {
          Breakpoint.xs => const Style(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            background: ui.Color(0xFFE57373),
            borderRadius: 8.0,
            textStyle: TextStyle(
              color: ui.Color(0xFFFFFFFF),
              fontSize: 12,
              fontWeight: ui.FontWeight.bold,
            ),
          ),
          Breakpoint.sm || Breakpoint.md => const Style(
            padding: EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            background: ui.Color(0xFF64B5F6),
            borderRadius: 12.0,
            textStyle: TextStyle(
              color: ui.Color(0xFFFFFFFF),
              fontSize: 14,
              fontWeight: ui.FontWeight.bold,
            ),
          ),
          Breakpoint.lg || Breakpoint.xl => const Style(
            padding: EdgeInsets.symmetric(horizontal: 32, vertical: 20),
            background: ui.Color(0xFF81C784),
            borderRadius: 16.0,
            textStyle: TextStyle(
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
        classes: const [rcCard],
        label:
            'Breakpoint: $bpName (${mediaQuery.width.toStringAsFixed(0)}x${mediaQuery.height.toStringAsFixed(0)})',
        onPressed: () {},
      ),
    );
  }
}
