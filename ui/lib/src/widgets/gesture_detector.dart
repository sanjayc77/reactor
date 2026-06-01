import 'package:reactor_ui/reactor_ui.dart';

class GestureDetector extends Component {
  final Component child;
  final void Function(PointerDownEvent)? onPointerDown;
  final void Function(PointerMoveEvent)? onPointerMove;
  final void Function(PointerUpEvent)? onPointerUp;
  final void Function(PointerHoverEvent)? onPointerHover;
  final void Function(PointerEnterEvent)? onPointerEnter;
  final void Function(PointerExitEvent)? onPointerExit;
  final void Function(PointerScrollEvent)? onPointerScroll;
  final void Function()? onTap;
  final void Function(PointerDownEvent)? onTapDown;
  final void Function(PointerUpEvent)? onTapUp;
  final void Function()? onTapCancel;

  const GestureDetector({
    super.key,
    required this.child,
    this.onPointerDown,
    this.onPointerMove,
    this.onPointerUp,
    this.onPointerHover,
    this.onPointerEnter,
    this.onPointerExit,
    this.onPointerScroll,
    this.onTap,
    this.onTapDown,
    this.onTapUp,
    this.onTapCancel,
  });

  @override
  get props => (child,);

  @override
  Iterable<Component>? render() => [child];
}
