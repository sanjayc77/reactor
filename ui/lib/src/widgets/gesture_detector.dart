import 'dart:ui' as ui;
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
  final void Function(PointerDownEvent)? onDoubleTap;
  final void Function(PointerDownEvent)? onTripleTap;
  final void Function(PointerDownEvent)? onTapDown;
  final void Function(PointerUpEvent)? onTapUp;
  final void Function()? onTapCancel;
  final void Function(PointerDownEvent)? onPanStart;
  final void Function(ui.Offset)? onPanUpdate;
  final void Function()? onPanEnd;
  final void Function()? onPanCancel;
  final double? touchSlop;

  const GestureDetector({
    Key? key,
    required this.child,
    this.onPointerDown,
    this.onPointerMove,
    this.onPointerUp,
    this.onPointerHover,
    this.onPointerEnter,
    this.onPointerExit,
    this.onPointerScroll,
    this.onTap,
    this.onDoubleTap,
    this.onTripleTap,
    this.onTapDown,
    this.onTapUp,
    this.onTapCancel,
    this.onPanStart,
    this.onPanUpdate,
    this.onPanEnd,
    this.onPanCancel,
    this.touchSlop,
  }) : super(key: key);

  @override
  get props => (child, touchSlop);

  @override
  Iterable<Component>? render() => child;
}
