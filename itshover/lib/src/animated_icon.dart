import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import 'spec.dart';
import 'painters.dart';

enum ItshoverTrigger {
  hover,
  press,
  tap,
}

class ItshoverIcon extends Component {
  final AnimatedIconSpec<dynamic> spec;
  final double size;
  final ui.Color? color;
  final double? strokeWidth;
  final bool animated;
  final ItshoverTrigger trigger;

  const ItshoverIcon(
    this.spec, {
    super.key,
    this.size = 24.0,
    this.color,
    this.strokeWidth,
    this.animated = true,
    this.trigger = ItshoverTrigger.hover,
  });

  @override
  get props => (spec, size, color, strokeWidth, animated, trigger);

  @override
  Iterable<Component>? render() {
    if (!animated) {
      return [
        Render(
          constraints: BoxConstraints.tight(ui.Size(size, size)),
          measure: (children) => Layout(
            size: ui.Size(size, size),
            painter: ItshoverStaticPainter(
              spec: spec,
              color: color,
              strokeWidth: strokeWidth,
            ),
          ),
        ),
      ];
    }

    final isHovered = useHover();
    final isPressed = usePressed();
    final isTapped = useTapped();

    final bool isActive;
    final bool shouldLoop;

    switch (trigger) {
      case ItshoverTrigger.hover:
        isActive = isHovered || isPressed;
        shouldLoop = spec.looping && isActive;
        break;
      case ItshoverTrigger.press:
        isActive = isPressed;
        shouldLoop = spec.looping && isActive;
        break;
      case ItshoverTrigger.tap:
        isActive = false;
        shouldLoop = false;
        break;
    }

    final player = useMemo(() => TimelinePlayer<dynamic>(), [spec]);

    useEffect(() {
      if (trigger != ItshoverTrigger.tap) {
        if (isActive) {
          player.animateTo(spec.startTimeline);
        } else {
          player.animateTo(spec.stopTimeline);
        }
      }
      return null;
    }, [isActive]);

    useEffect(() {
      if (trigger == ItshoverTrigger.tap && isTapped) {
        player.playSequence(spec.startTimeline, spec.stopTimeline);
      }
      return null;
    }, [isTapped]);

    final lastElapsedRef = useRef(0);
    final isFirstFrameRef = useRef(true);
    final (_, triggerRebuild) = useState(0);

    useFrame((elapsed) {
      final currentMs = elapsed.inMilliseconds;
      if (isFirstFrameRef.value) {
        isFirstFrameRef.value = false;
        lastElapsedRef.value = currentMs;
      }
      var deltaMs = currentMs - lastElapsedRef.value;
      if (deltaMs < 0) {
        deltaMs = currentMs;
      }
      lastElapsedRef.value = currentMs;

      player.tick(Duration(milliseconds: deltaMs), loop: shouldLoop);
      triggerRebuild(player.playheadMs);
    });

    useEffect(() {
      isFirstFrameRef.value = true;
      return null;
    }, [isActive, isTapped]);

    final renderChild = Render(
      constraints: BoxConstraints.tight(ui.Size(size, size)),
      measure: (children) => Layout(
        size: ui.Size(size, size),
        painter: ItshoverAnimatedPainter(
          spec: spec,
          playerState: player.currentValues,
          color: color,
          strokeWidth: strokeWidth,
        ),
      ),
    );

    if (trigger == ItshoverTrigger.tap) {
      return [
        GestureDetector(
          onTap: () {}, // empty handler to act as a tap target
          child: renderChild,
        ),
      ];
    }

    return [renderChild];
  }
}
