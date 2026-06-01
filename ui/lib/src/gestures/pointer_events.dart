import 'dart:ui' as ui;

class PointerEvent {
  final ui.Offset position;
  final ui.Offset localPosition;
  final int pointer;
  final Duration timeStamp;
  final ui.PointerChange change;
  final ui.PointerDeviceKind kind;

  bool _isPropagationStopped = false;
  bool get isPropagationStopped => _isPropagationStopped;

  PointerEvent({
    required this.position,
    required this.localPosition,
    required this.pointer,
    required this.timeStamp,
    required this.change,
    required this.kind,
  });

  void stopPropagation() {
    _isPropagationStopped = true;
  }

  PointerEvent copyWith({
    ui.Offset? position,
    ui.Offset? localPosition,
    int? pointer,
    Duration? timeStamp,
    ui.PointerChange? change,
    ui.PointerDeviceKind? kind,
  }) {
    return PointerEvent(
      position: position ?? this.position,
      localPosition: localPosition ?? this.localPosition,
      pointer: pointer ?? this.pointer,
      timeStamp: timeStamp ?? this.timeStamp,
      change: change ?? this.change,
      kind: kind ?? this.kind,
    );
  }
}

class PointerDownEvent extends PointerEvent {
  PointerDownEvent({
    required super.position,
    required super.localPosition,
    required super.pointer,
    required super.timeStamp,
    required super.change,
    required super.kind,
  });

  @override
  PointerDownEvent copyWith({
    ui.Offset? position,
    ui.Offset? localPosition,
    int? pointer,
    Duration? timeStamp,
    ui.PointerChange? change,
    ui.PointerDeviceKind? kind,
  }) {
    return PointerDownEvent(
      position: position ?? this.position,
      localPosition: localPosition ?? this.localPosition,
      pointer: pointer ?? this.pointer,
      timeStamp: timeStamp ?? this.timeStamp,
      change: change ?? this.change,
      kind: kind ?? this.kind,
    );
  }
}

class PointerMoveEvent extends PointerEvent {
  PointerMoveEvent({
    required super.position,
    required super.localPosition,
    required super.pointer,
    required super.timeStamp,
    required super.change,
    required super.kind,
  });

  @override
  PointerMoveEvent copyWith({
    ui.Offset? position,
    ui.Offset? localPosition,
    int? pointer,
    Duration? timeStamp,
    ui.PointerChange? change,
    ui.PointerDeviceKind? kind,
  }) {
    return PointerMoveEvent(
      position: position ?? this.position,
      localPosition: localPosition ?? this.localPosition,
      pointer: pointer ?? this.pointer,
      timeStamp: timeStamp ?? this.timeStamp,
      change: change ?? this.change,
      kind: kind ?? this.kind,
    );
  }
}

class PointerUpEvent extends PointerEvent {
  PointerUpEvent({
    required super.position,
    required super.localPosition,
    required super.pointer,
    required super.timeStamp,
    required super.change,
    required super.kind,
  });

  @override
  PointerUpEvent copyWith({
    ui.Offset? position,
    ui.Offset? localPosition,
    int? pointer,
    Duration? timeStamp,
    ui.PointerChange? change,
    ui.PointerDeviceKind? kind,
  }) {
    return PointerUpEvent(
      position: position ?? this.position,
      localPosition: localPosition ?? this.localPosition,
      pointer: pointer ?? this.pointer,
      timeStamp: timeStamp ?? this.timeStamp,
      change: change ?? this.change,
      kind: kind ?? this.kind,
    );
  }
}

class PointerHoverEvent extends PointerEvent {
  PointerHoverEvent({
    required super.position,
    required super.localPosition,
    required super.pointer,
    required super.timeStamp,
    required super.change,
    required super.kind,
  });

  @override
  PointerHoverEvent copyWith({
    ui.Offset? position,
    ui.Offset? localPosition,
    int? pointer,
    Duration? timeStamp,
    ui.PointerChange? change,
    ui.PointerDeviceKind? kind,
  }) {
    return PointerHoverEvent(
      position: position ?? this.position,
      localPosition: localPosition ?? this.localPosition,
      pointer: pointer ?? this.pointer,
      timeStamp: timeStamp ?? this.timeStamp,
      change: change ?? this.change,
      kind: kind ?? this.kind,
    );
  }
}

class PointerEnterEvent extends PointerEvent {
  PointerEnterEvent({
    required super.position,
    required super.localPosition,
    required super.pointer,
    required super.timeStamp,
    required super.change,
    required super.kind,
  });

  @override
  PointerEnterEvent copyWith({
    ui.Offset? position,
    ui.Offset? localPosition,
    int? pointer,
    Duration? timeStamp,
    ui.PointerChange? change,
    ui.PointerDeviceKind? kind,
  }) {
    return PointerEnterEvent(
      position: position ?? this.position,
      localPosition: localPosition ?? this.localPosition,
      pointer: pointer ?? this.pointer,
      timeStamp: timeStamp ?? this.timeStamp,
      change: change ?? this.change,
      kind: kind ?? this.kind,
    );
  }
}

class PointerExitEvent extends PointerEvent {
  PointerExitEvent({
    required super.position,
    required super.localPosition,
    required super.pointer,
    required super.timeStamp,
    required super.change,
    required super.kind,
  });

  @override
  PointerExitEvent copyWith({
    ui.Offset? position,
    ui.Offset? localPosition,
    int? pointer,
    Duration? timeStamp,
    ui.PointerChange? change,
    ui.PointerDeviceKind? kind,
  }) {
    return PointerExitEvent(
      position: position ?? this.position,
      localPosition: localPosition ?? this.localPosition,
      pointer: pointer ?? this.pointer,
      timeStamp: timeStamp ?? this.timeStamp,
      change: change ?? this.change,
      kind: kind ?? this.kind,
    );
  }
}

class PointerScrollEvent extends PointerEvent {
  final ui.Offset scrollDelta;

  PointerScrollEvent({
    required super.position,
    required super.localPosition,
    required super.pointer,
    required super.timeStamp,
    required super.change,
    required super.kind,
    required this.scrollDelta,
  });

  @override
  PointerScrollEvent copyWith({
    ui.Offset? position,
    ui.Offset? localPosition,
    int? pointer,
    Duration? timeStamp,
    ui.PointerChange? change,
    ui.PointerDeviceKind? kind,
    ui.Offset? scrollDelta,
  }) {
    return PointerScrollEvent(
      position: position ?? this.position,
      localPosition: localPosition ?? this.localPosition,
      pointer: pointer ?? this.pointer,
      timeStamp: timeStamp ?? this.timeStamp,
      change: change ?? this.change,
      kind: kind ?? this.kind,
      scrollDelta: scrollDelta ?? this.scrollDelta,
    );
  }
}
