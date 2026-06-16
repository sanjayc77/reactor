import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import 'spec.dart';
import 'painters.dart';

class ItshoverIcon extends Component {
  final AnimatedIconSpec<dynamic> spec;
  final double size;
  final ui.Color? color;
  final double? strokeWidth;
  final bool animated;

  const ItshoverIcon(
    this.spec, {
    super.key,
    this.size = 24.0,
    this.color,
    this.strokeWidth,
    this.animated = true,
  });

  @override
  get props => (spec, size, color, strokeWidth, animated);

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
    final isActive = isHovered || isPressed;

    final player = useMemo(() => TimelinePlayer<dynamic>(), [spec]);

    useEffect(() {
      if (isActive) {
        player.animateTo(spec.startTimeline);
      } else {
        player.animateTo(spec.stopTimeline);
      }
      return null;
    }, [isActive]);

    final lastElapsedRef = useRef(0);
    final (_, triggerRebuild) = useState(0);

    useFrame((elapsed) {
      final currentMs = elapsed.inMilliseconds;
      var deltaMs = currentMs - lastElapsedRef.value;
      if (deltaMs < 0) {
        deltaMs = currentMs;
      }
      lastElapsedRef.value = currentMs;

      player.tick(Duration(milliseconds: deltaMs));
      triggerRebuild(player.playheadMs);
    });

    useEffect(() {
      lastElapsedRef.value = 0;
      return null;
    }, [isActive]);

    return [
      Render(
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
      ),
    ];
  }
}
