import 'dart:ui' as ui;
import 'pointer_events.dart';
import 'gesture_arena.dart';

class TapGestureRecognizer implements GestureArenaMember {
  final int pointer;
  final dynamic fiber; // IFiber
  final void Function()? onTap;
  final void Function(PointerDownEvent)? onTapDown;
  final void Function(PointerUpEvent)? onTapUp;
  final void Function()? onTapCancel;
  final GestureArenaManager arena;

  final double? touchSlop;
  double _effectiveSlop = 18.0;
  bool _isAcceptedByArena = false;
  bool _isRejected = false;
  bool _hasPointerUpOccurred = false;
  ui.Offset? _startPosition;

  TapGestureRecognizer({
    required this.pointer,
    required this.fiber,
    this.onTap,
    this.onTapDown,
    this.onTapUp,
    this.onTapCancel,
    required this.arena,
    this.touchSlop,
  });

  void handlePointerDown(PointerDownEvent event) {
    _startPosition = event.localPosition;
    _effectiveSlop =
        touchSlop ?? (event.kind == ui.PointerDeviceKind.mouse ? 2.0 : 18.0);
    arena.add(pointer, this);
    onTapDown?.call(event);
  }

  void handlePointerMove(PointerMoveEvent event) {
    if (_isRejected) return;
    if (_startPosition != null) {
      final delta = event.localPosition - _startPosition!;
      if (delta.distance > _effectiveSlop) {
        arena.reject(pointer, this);
      }
    }
  }

  void handlePointerUp(PointerUpEvent event) {
    if (!_isRejected) {
      _hasPointerUpOccurred = true;
      onTapUp?.call(event);
      if (_isAcceptedByArena) {
        onTap?.call();
      } else {
        arena.win(pointer, this);
      }
    }
  }

  @override
  void acceptGesture(int pointer) {
    _isAcceptedByArena = true;
    if (_hasPointerUpOccurred) {
      onTap?.call();
    }
  }

  @override
  void rejectGesture(int pointer) {
    _isRejected = true;
    onTapCancel?.call();
  }
}
