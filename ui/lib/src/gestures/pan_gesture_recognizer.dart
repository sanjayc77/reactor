import 'dart:ui' as ui;
import 'pointer_events.dart';
import 'gesture_arena.dart';

class PanGestureRecognizer implements GestureArenaMember {
  final int pointer;
  final dynamic fiber; // IFiber
  final void Function(PointerDownEvent)? onPanStart;
  final void Function(ui.Offset delta)? onPanUpdate;
  final void Function()? onPanEnd;
  final void Function()? onPanCancel;
  final GestureArenaManager arena;

  final double touchSlop;
  bool _isAccepted = false;
  bool _isRejected = false;
  ui.Offset? _startPosition;
  ui.Offset? _lastPosition;
  PointerDownEvent? _downEvent;

  PanGestureRecognizer({
    required this.pointer,
    required this.fiber,
    this.onPanStart,
    this.onPanUpdate,
    this.onPanEnd,
    this.onPanCancel,
    required this.arena,
    this.touchSlop = 18.0,
  });

  void handlePointerDown(PointerDownEvent event) {
    _startPosition = event.localPosition;
    _lastPosition = event.localPosition;
    _downEvent = event;
    arena.add(pointer, this);
  }

  void handlePointerMove(PointerMoveEvent event) {
    if (_isRejected) return;
    
    final currentLocalPos = event.localPosition;
    
    if (!_isAccepted && _startPosition != null) {
      final delta = currentLocalPos - _startPosition!;
      if (delta.distance > touchSlop) {
        arena.win(pointer, this);
      }
    }

    if (_isAccepted && _lastPosition != null) {
      final delta = currentLocalPos - _lastPosition!;
      onPanUpdate?.call(delta);
    }

    _lastPosition = currentLocalPos;
  }

  void handlePointerUp(PointerUpEvent event) {
    if (_isAccepted) {
      onPanEnd?.call();
    } else {
      arena.reject(pointer, this);
    }
  }

  @override
  void acceptGesture(int pointer) {
    if (!_isAccepted) {
      _isAccepted = true;
      if (_downEvent != null) {
        onPanStart?.call(_downEvent!);
      }
    }
  }

  @override
  void rejectGesture(int pointer) {
    _isRejected = true;
    if (_isAccepted) {
      onPanCancel?.call();
    }
  }
}
