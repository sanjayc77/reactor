import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';

/// A system component that manages and dispatches pointer interaction events.
///
/// It coordinates hit-testing, gesture bubbling, and hover/press state changes
/// within the view.
class EventSystem extends Component {
  final Component child;
  final View view;

  const EventSystem({super.key, required this.child, required this.view});

  @override
  get props => (child, view);

  @override
  Iterable<Component>? render() {
    final hoveredFiberIdsByPointer = useRef<Map<int, Set<int>>>({});
    final arenaManager = useRef(GestureArenaManager());
    final activeRecognizers = useRef<Map<int, List<dynamic>>>({});
    final tapTracker = useRef<Map<int, _TapHistory>>({});

    final (globalHoveredFibers, setGlobalHoveredFibers) = useState<Set<int>>(
      const {},
    );
    final (globalPressedFibers, setGlobalPressedFibers) = useState<Set<int>>(
      const {},
    );
    final (globalTappedFibers, setGlobalTappedFibers) = useState<Set<int>>(
      const {},
    );

    final hoveredRef = useRef(globalHoveredFibers);
    hoveredRef.value = globalHoveredFibers;
    final pressedRef = useRef(globalPressedFibers);
    pressedRef.value = globalPressedFibers;

    useFrame((_) {
      setGlobalTappedFibers(const {});
    }, active: globalTappedFibers.isNotEmpty);

    useResource((dispose) {
      view.pointerDispatcher = (ui.PointerData data) {
        _handlePointerData(
          data,
          hoveredFiberIdsByPointer: hoveredFiberIdsByPointer,
          arenaManager: arenaManager,
          activeRecognizers: activeRecognizers,
          tapTracker: tapTracker,
          hoveredRef: hoveredRef,
          pressedRef: pressedRef,
          setGlobalHoveredFibers: setGlobalHoveredFibers,
          setGlobalPressedFibers: setGlobalPressedFibers,
          setGlobalTappedFibers: setGlobalTappedFibers,
        );
      };
      dispose(() {
        view.pointerDispatcher = null;
      });
      return null;
    }, [view]);

    return ContextProvider<Set<int>>(
      context: hoverContext,
      value: globalHoveredFibers,
      child: ContextProvider<Set<int>>(
        context: pressedContext,
        value: globalPressedFibers,
        child: ContextProvider<Set<int>>(
          context: tappedContext,
          value: globalTappedFibers,
          child: child,
        ),
      ),
    );
  }

  void _handlePointerData(
    ui.PointerData data, {
    required Ref<Map<int, Set<int>>> hoveredFiberIdsByPointer,
    required Ref<GestureArenaManager> arenaManager,
    required Ref<Map<int, List<dynamic>>> activeRecognizers,
    required Ref<Map<int, _TapHistory>> tapTracker,
    required Ref<Set<int>> hoveredRef,
    required Ref<Set<int>> pressedRef,
    required void Function(Set<int>) setGlobalHoveredFibers,
    required void Function(Set<int>) setGlobalPressedFibers,
    required void Function(Set<int>) setGlobalTappedFibers,
  }) {
    final rootLayout = view.layout;
    if (rootLayout == null) return;

    final double ratio = view.devicePixelRatio;
    final ui.Offset logicalOffset =
        ui.Offset(data.physicalX, data.physicalY) / ratio;

    // 1. Perform hit test to get path of HitEntries
    final List<HitEntry> hitPath = [];
    rootLayout.hitTest(logicalOffset, hitPath);

    // 2. Map hitPath layout fibers to lists/sets
    final List<IFiber> hitFibers = [];
    final Set<int> hitFiberIds = {};
    if (hitPath.isNotEmpty) {
      final leafFiber = hitPath.first.layout.fiber;
      if (leafFiber != null) {
        bubbleFiber(leafFiber, (fiber) {
          hitFibers.add(fiber);
          hitFiberIds.add(fiber.id);
          return true;
        });
      }
    }

    final context = _PointerEventContext(
      data: data,
      ratio: ratio,
      logicalOffset: logicalOffset,
      hitPath: hitPath,
      hitFibers: hitFibers,
      hitFiberIds: hitFiberIds,
      timeStamp: data.timeStamp,
      pointer: data.device,
      change: data.change,
      kind: data.kind,
    );

    switch (context.change) {
      case ui.PointerChange.down:
        _handlePointerDown(
          context,
          pressedRef: pressedRef,
          setGlobalPressedFibers: setGlobalPressedFibers,
          setGlobalTappedFibers: setGlobalTappedFibers,
          arenaManager: arenaManager,
          activeRecognizers: activeRecognizers,
          tapTracker: tapTracker,
        );
        break;
      case ui.PointerChange.move:
      case ui.PointerChange.hover:
        _handlePointerMoveOrHover(
          context,
          hoveredFiberIdsByPointer: hoveredFiberIdsByPointer,
          hoveredRef: hoveredRef,
          setGlobalHoveredFibers: setGlobalHoveredFibers,
          activeRecognizers: activeRecognizers,
        );
        break;
      case ui.PointerChange.up:
        _handlePointerUp(
          context,
          pressedRef: pressedRef,
          setGlobalPressedFibers: setGlobalPressedFibers,
          arenaManager: arenaManager,
          activeRecognizers: activeRecognizers,
        );
        break;
      case ui.PointerChange.cancel:
        _handlePointerCancel(
          context,
          pressedRef: pressedRef,
          setGlobalPressedFibers: setGlobalPressedFibers,
          arenaManager: arenaManager,
          activeRecognizers: activeRecognizers,
        );
        break;
      default:
        break;
    }
  }

  void _handlePointerDown(
    _PointerEventContext ctx, {
    required Ref<Set<int>> pressedRef,
    required void Function(Set<int>) setGlobalPressedFibers,
    required void Function(Set<int>) setGlobalTappedFibers,
    required Ref<GestureArenaManager> arenaManager,
    required Ref<Map<int, List<dynamic>>> activeRecognizers,
    required Ref<Map<int, _TapHistory>> tapTracker,
  }) {
    ctx.bubblePointerEvent<PointerDownEvent>(
      PointerDownEvent.new,
      (detector, event) => detector.onPointerDown?.call(event),
    );

    final pointer = ctx.pointer;
    final List<dynamic> recognizers = [];

    // For every detector on the hit path, set up appropriate recognizers
    for (final f in ctx.hitFibers) {
      final comp = f.component;
      if (comp is GestureDetector) {
        final hasTap =
            comp.onTap != null ||
            comp.onDoubleTap != null ||
            comp.onTripleTap != null ||
            comp.onTapDown != null ||
            comp.onTapUp != null ||
            comp.onTapCancel != null;
        if (hasTap) {
          final tapEvent = PointerDownEvent(
            position: ctx.logicalOffset,
            localPosition: ctx.getLocalPositionForFiber(f),
            pointer: ctx.pointer,
            timeStamp: ctx.timeStamp,
            change: ctx.change,
            kind: ctx.kind,
          );
          final recognizer = TapGestureRecognizer(
            pointer: pointer,
            fiber: f,
            onTap: () {
              final tappedIds = <int>{};
              bubbleFiber(f, (parent) {
                tappedIds.add(parent.id);
                return true;
              });
              setGlobalTappedFibers(tappedIds);
              comp.onTap?.call();

              final now = ctx.timeStamp;
              final pos = ctx.logicalOffset;
              final history = tapTracker.value[f.id];

              int count = 1;
              if (history != null) {
                final timeDiff = now - history.lastTime;
                final dist = (pos - history.lastPosition).distance;
                final slop =
                    comp.touchSlop ??
                    (ctx.kind == ui.PointerDeviceKind.mouse ? 2.0 : 18.0);
                if (timeDiff <= const Duration(milliseconds: 300) &&
                    dist <= slop * 2.0) {
                  count = history.count + 1;
                }
              }
              tapTracker.value[f.id] = _TapHistory(
                count: count,
                lastTime: now,
                lastPosition: pos,
              );

              if (count == 2) {
                comp.onDoubleTap?.call(tapEvent);
              } else if (count >= 3) {
                comp.onTripleTap?.call(tapEvent);
              }
            },
            onTapDown: comp.onTapDown,
            onTapUp: comp.onTapUp,
            onTapCancel: comp.onTapCancel,
            arena: arenaManager.value,
            touchSlop: comp.touchSlop,
          );
          recognizers.add(recognizer);
          recognizer.handlePointerDown(tapEvent);
        }

        final hasPan =
            comp.onPanStart != null ||
            comp.onPanUpdate != null ||
            comp.onPanEnd != null ||
            comp.onPanCancel != null;
        if (hasPan) {
          final panEvent = PointerDownEvent(
            position: ctx.logicalOffset,
            localPosition: ctx.getLocalPositionForFiber(f),
            pointer: ctx.pointer,
            timeStamp: ctx.timeStamp,
            change: ctx.change,
            kind: ctx.kind,
          );
          final recognizer = PanGestureRecognizer(
            pointer: pointer,
            fiber: f,
            onPanStart: comp.onPanStart,
            onPanUpdate: comp.onPanUpdate,
            onPanEnd: comp.onPanEnd,
            onPanCancel: comp.onPanCancel,
            arena: arenaManager.value,
            touchSlop: comp.touchSlop,
          );
          recognizers.add(recognizer);
          recognizer.handlePointerDown(panEvent);
        }
      }
    }

    if (recognizers.isNotEmpty) {
      activeRecognizers.value[pointer] = recognizers;
    }

    // Close the arena for this pointer sequence to allow
    // single-candidate resolution.
    arenaManager.value.close(pointer);

    final newPressed = pressedRef.value.union({
      for (final f in ctx.hitFibers) f.id,
    });
    setGlobalPressedFibers(newPressed);
  }

  void _handlePointerMoveOrHover(
    _PointerEventContext ctx, {
    required Ref<Map<int, Set<int>>> hoveredFiberIdsByPointer,
    required Ref<Set<int>> hoveredRef,
    required void Function(Set<int>) setGlobalHoveredFibers,
    required Ref<Map<int, List<dynamic>>> activeRecognizers,
  }) {
    final oldHovered =
        hoveredFiberIdsByPointer.value[ctx.pointer] ?? const <int>{};
    final newHovered = ctx.hitFiberIds;

    // Exited fibers
    final exited = oldHovered.difference(newHovered);
    for (final id in exited) {
      final targetFiber = findFiberWithId(
        view.renderer.reconciler.rootFiber,
        id,
      );
      if (targetFiber != null && targetFiber.component is GestureDetector) {
        final detector = targetFiber.component as GestureDetector;
        detector.onPointerExit?.call(
          PointerExitEvent(
            position: ctx.logicalOffset,
            localPosition: ctx.logicalOffset,
            pointer: ctx.pointer,
            timeStamp: ctx.timeStamp,
            change: ctx.change,
            kind: ctx.kind,
          ),
        );
      }
    }

    // Entered fibers
    final entered = newHovered.difference(oldHovered);
    for (final id in entered) {
      final targetFiber = findFiberWithId(
        view.renderer.reconciler.rootFiber,
        id,
      );
      if (targetFiber != null && targetFiber.component is GestureDetector) {
        final detector = targetFiber.component as GestureDetector;
        detector.onPointerEnter?.call(
          PointerEnterEvent(
            position: ctx.logicalOffset,
            localPosition: ctx.getLocalPositionForFiber(targetFiber),
            pointer: ctx.pointer,
            timeStamp: ctx.timeStamp,
            change: ctx.change,
            kind: ctx.kind,
          ),
        );
      }
    }

    hoveredFiberIdsByPointer.value[ctx.pointer] = newHovered;

    // Update global hover set and context
    final allHovered = <int>{};
    for (final set in hoveredFiberIdsByPointer.value.values) {
      allHovered.addAll(set);
    }
    if (!_setEquals(hoveredRef.value, allHovered)) {
      setGlobalHoveredFibers(allHovered);
    }

    // Forward move events to active recognizers
    final pointer = ctx.pointer;
    final recognizers = activeRecognizers.value[pointer];
    if (recognizers != null && ctx.change == ui.PointerChange.move) {
      for (final recognizer in recognizers) {
        final localPosition = ctx.getLocalPositionForFiber(recognizer.fiber);
        final moveEvent = PointerMoveEvent(
          position: ctx.logicalOffset,
          localPosition: localPosition,
          pointer: ctx.pointer,
          timeStamp: ctx.timeStamp,
          change: ctx.change,
          kind: ctx.kind,
        );
        recognizer.handlePointerMove(moveEvent);
      }
    }

    if (ctx.data.signalKind == ui.PointerSignalKind.scroll) {
      final scrollDelta =
          ui.Offset(ctx.data.scrollDeltaX, ctx.data.scrollDeltaY) / ctx.ratio;
      ctx.bubblePointerEvent<PointerScrollEvent>(({
        required change,
        required kind,
        required localPosition,
        required pointer,
        required position,
        required timeStamp,
      }) {
        return PointerScrollEvent(
          position: position,
          localPosition: localPosition,
          pointer: pointer,
          timeStamp: timeStamp,
          change: change,
          kind: kind,
          scrollDelta: scrollDelta,
        );
      }, (detector, event) => detector.onPointerScroll?.call(event));
    } else {
      ctx.bubblePointerEvent<PointerMoveEvent>(
        PointerMoveEvent.new,
        (detector, event) => detector.onPointerMove?.call(event),
      );
      ctx.bubblePointerEvent<PointerHoverEvent>(
        PointerHoverEvent.new,
        (detector, event) => detector.onPointerHover?.call(event),
      );
    }
  }

  void _handlePointerUp(
    _PointerEventContext ctx, {
    required Ref<Set<int>> pressedRef,
    required void Function(Set<int>) setGlobalPressedFibers,
    required Ref<GestureArenaManager> arenaManager,
    required Ref<Map<int, List<dynamic>>> activeRecognizers,
  }) {
    ctx.bubblePointerEvent<PointerUpEvent>(
      PointerUpEvent.new,
      (detector, event) => detector.onPointerUp?.call(event),
    );

    final pointer = ctx.pointer;
    final recognizers = activeRecognizers.value[pointer];
    if (recognizers != null) {
      for (final recognizer in recognizers) {
        final isHit = ctx.hitFiberIds.contains(recognizer.fiber.id);
        if (!isHit) {
          recognizer.rejectGesture(pointer);
        }
        final localPosition = ctx.getLocalPositionForFiber(recognizer.fiber);
        final upEvent = PointerUpEvent(
          position: ctx.logicalOffset,
          localPosition: localPosition,
          pointer: ctx.pointer,
          timeStamp: ctx.timeStamp,
          change: ctx.change,
          kind: ctx.kind,
        );
        recognizer.handlePointerUp(upEvent);
      }
    }

    // Sweep remaining unresolved gestures
    arenaManager.value.sweep(pointer);
    activeRecognizers.value.remove(pointer);

    final newPressed = pressedRef.value.difference(ctx.hitFiberIds);
    setGlobalPressedFibers(newPressed);
  }

  void _handlePointerCancel(
    _PointerEventContext ctx, {
    required Ref<Set<int>> pressedRef,
    required void Function(Set<int>) setGlobalPressedFibers,
    required Ref<GestureArenaManager> arenaManager,
    required Ref<Map<int, List<dynamic>>> activeRecognizers,
  }) {
    final pointer = ctx.pointer;
    final recognizers = activeRecognizers.value[pointer];
    if (recognizers != null) {
      for (final recognizer in recognizers) {
        arenaManager.value.reject(pointer, recognizer);
      }
    }
    arenaManager.value.sweep(pointer);
    activeRecognizers.value.remove(pointer);

    final newPressed = pressedRef.value.difference(ctx.hitFiberIds);
    setGlobalPressedFibers(newPressed);
  }

  bool _setEquals<E>(Set<E> a, Set<E> b) {
    if (a.length != b.length) return false;
    return a.containsAll(b);
  }
}

class _PointerEventContext {
  final ui.PointerData data;
  final double ratio;
  final ui.Offset logicalOffset;
  final List<HitEntry> hitPath;
  final List<IFiber> hitFibers;
  final Set<int> hitFiberIds;

  final Duration timeStamp;
  final int pointer;
  final ui.PointerChange change;
  final ui.PointerDeviceKind kind;

  _PointerEventContext({
    required this.data,
    required this.ratio,
    required this.logicalOffset,
    required this.hitPath,
    required this.hitFibers,
    required this.hitFiberIds,
    required this.timeStamp,
    required this.pointer,
    required this.change,
    required this.kind,
  });

  /// Helper to calculate localPosition relative to the layout bounds that
  /// corresponds to a fiber
  ui.Offset getLocalPositionForFiber(IFiber fiber) {
    for (final entry in hitPath.reversed) {
      final layoutFiber = entry.layout.fiber;
      if (layoutFiber != null) {
        bool matches = false;
        bubbleFiber(layoutFiber, (current) {
          if (current == fiber) {
            matches = true;
            return false;
          }
          return true;
        });
        if (matches) return entry.untransformedLocalPosition;
      }
    }
    return logicalOffset; // fallback
  }

  /// A helper to bubble pointer events
  void bubblePointerEvent<T extends PointerEvent>(
    T Function({
      required ui.Offset position,
      required ui.Offset localPosition,
      required int pointer,
      required Duration timeStamp,
      required ui.PointerChange change,
      required ui.PointerDeviceKind kind,
    })
    eventCreator,
    void Function(GestureDetector, T) dispatchCallback,
  ) {
    for (final f in hitFibers) {
      final component = f.component;
      if (component is GestureDetector) {
        final event = eventCreator(
          position: logicalOffset,
          localPosition: getLocalPositionForFiber(f),
          pointer: pointer,
          timeStamp: timeStamp,
          change: change,
          kind: kind,
        );
        dispatchCallback(component, event);
        if (event.isPropagationStopped) {
          break;
        }
      }
    }
  }
}

class _TapHistory {
  final int count;
  final Duration lastTime;
  final ui.Offset lastPosition;

  const _TapHistory({
    required this.count,
    required this.lastTime,
    required this.lastPosition,
  });
}
