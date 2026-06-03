import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import '../services/view.dart';

/// A system component that manages and dispatches pointer interaction events.
///
/// It coordinates hit-testing, gesture bubbling, and hover/press state changes
/// within the view.
class EventSystem extends Component {
  final Component child;
  final View view;

  const EventSystem({
    super.key,
    required this.child,
    required this.view,
  });

  @override
  get props => (child, view);

  @override
  Iterable<Component>? render() {
    final hoveredFiberIdsByPointer = useRef<Map<int, Set<int>>>({});
    final activeTapTargetFiberIds = useRef<Map<int, int>>({});

    final (globalHoveredFibers, setGlobalHoveredFibers) =
        useState<Set<int>>(const {});
    final (globalPressedFibers, setGlobalPressedFibers) =
        useState<Set<int>>(const {});

    final hoveredRef = useRef(globalHoveredFibers);
    hoveredRef.value = globalHoveredFibers;
    final pressedRef = useRef(globalPressedFibers);
    pressedRef.value = globalPressedFibers;

    useResource((dispose) {
      view.pointerDispatcher = (ui.PointerData data) {
        _handlePointerData(
          data,
          hoveredFiberIdsByPointer: hoveredFiberIdsByPointer,
          activeTapTargetFiberIds: activeTapTargetFiberIds,
          hoveredRef: hoveredRef,
          pressedRef: pressedRef,
          setGlobalHoveredFibers: setGlobalHoveredFibers,
          setGlobalPressedFibers: setGlobalPressedFibers,
        );
      };
      dispose(() {
        view.pointerDispatcher = null;
      });
      return null;
    }, [view]);

    return [
      ContextProvider<Set<int>>(
        context: hoverContext,
        value: globalHoveredFibers,
        child: ContextProvider<Set<int>>(
          context: pressedContext,
          value: globalPressedFibers,
          child: child,
        ),
      ),
    ];
  }

  void _handlePointerData(
    ui.PointerData data, {
    required Ref<Map<int, Set<int>>> hoveredFiberIdsByPointer,
    required Ref<Map<int, int>> activeTapTargetFiberIds,
    required Ref<Set<int>> hoveredRef,
    required Ref<Set<int>> pressedRef,
    required void Function(Set<int>) setGlobalHoveredFibers,
    required void Function(Set<int>) setGlobalPressedFibers,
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
          activeTapTargetFiberIds: activeTapTargetFiberIds,
          pressedRef: pressedRef,
          setGlobalPressedFibers: setGlobalPressedFibers,
        );
        break;
      case ui.PointerChange.move:
      case ui.PointerChange.hover:
        _handlePointerMoveOrHover(
          context,
          hoveredFiberIdsByPointer: hoveredFiberIdsByPointer,
          hoveredRef: hoveredRef,
          setGlobalHoveredFibers: setGlobalHoveredFibers,
        );
        break;
      case ui.PointerChange.up:
        _handlePointerUp(
          context,
          activeTapTargetFiberIds: activeTapTargetFiberIds,
          pressedRef: pressedRef,
          setGlobalPressedFibers: setGlobalPressedFibers,
        );
        break;
      case ui.PointerChange.cancel:
        _handlePointerCancel(
          context,
          activeTapTargetFiberIds: activeTapTargetFiberIds,
          pressedRef: pressedRef,
          setGlobalPressedFibers: setGlobalPressedFibers,
        );
        break;
      default:
        break;
    }
  }

  void _handlePointerDown(
    _PointerEventContext ctx, {
    required Ref<Map<int, int>> activeTapTargetFiberIds,
    required Ref<Set<int>> pressedRef,
    required void Function(Set<int>) setGlobalPressedFibers,
  }) {
    ctx.bubblePointerEvent<PointerDownEvent>(
      PointerDownEvent.new,
      (detector, event) => detector.onPointerDown?.call(event),
    );

    // Tap initiator setup
    GestureDetector? tapDetector;
    int? tapTargetId;
    for (final f in ctx.hitFibers) {
      final comp = f.component;
      if (comp is GestureDetector &&
          (comp.onTap != null || comp.onTapDown != null)) {
        tapDetector = comp;
        tapTargetId = f.id;
        break;
      }
    }

    if (tapDetector != null && tapTargetId != null) {
      activeTapTargetFiberIds.value[ctx.pointer] = tapTargetId;
      final targetFiber = findFiberWithId(
          view.renderer.reconciler.rootFiber, tapTargetId);
      if (targetFiber != null) {
        final event = PointerDownEvent(
          position: ctx.logicalOffset,
          localPosition: ctx.getLocalPositionForFiber(targetFiber),
          pointer: ctx.pointer,
          timeStamp: ctx.timeStamp,
          change: ctx.change,
          kind: ctx.kind,
        );
        tapDetector.onTapDown?.call(event);
      }
    }

    final newPressed = pressedRef.value.union({
      for (final f in ctx.hitFibers) f.id
    });
    setGlobalPressedFibers(newPressed);
  }

  void _handlePointerMoveOrHover(
    _PointerEventContext ctx, {
    required Ref<Map<int, Set<int>>> hoveredFiberIdsByPointer,
    required Ref<Set<int>> hoveredRef,
    required void Function(Set<int>) setGlobalHoveredFibers,
  }) {
    final oldHovered =
        hoveredFiberIdsByPointer.value[ctx.pointer] ?? const <int>{};
    final newHovered = ctx.hitFiberIds;

    // Exited fibers
    final exited = oldHovered.difference(newHovered);
    for (final id in exited) {
      final targetFiber =
          findFiberWithId(view.renderer.reconciler.rootFiber, id);
      if (targetFiber != null &&
          targetFiber.component is GestureDetector) {
        final detector = targetFiber.component as GestureDetector;
        detector.onPointerExit?.call(PointerExitEvent(
          position: ctx.logicalOffset,
          localPosition: ctx.logicalOffset,
          pointer: ctx.pointer,
          timeStamp: ctx.timeStamp,
          change: ctx.change,
          kind: ctx.kind,
        ));
      }
    }

    // Entered fibers
    final entered = newHovered.difference(oldHovered);
    for (final id in entered) {
      final targetFiber =
          findFiberWithId(view.renderer.reconciler.rootFiber, id);
      if (targetFiber != null &&
          targetFiber.component is GestureDetector) {
        final detector = targetFiber.component as GestureDetector;
        detector.onPointerEnter?.call(PointerEnterEvent(
          position: ctx.logicalOffset,
          localPosition: ctx.getLocalPositionForFiber(targetFiber),
          pointer: ctx.pointer,
          timeStamp: ctx.timeStamp,
          change: ctx.change,
          kind: ctx.kind,
        ));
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

    if (ctx.data.signalKind == ui.PointerSignalKind.scroll) {
      final scrollDelta =
          ui.Offset(ctx.data.scrollDeltaX, ctx.data.scrollDeltaY) / ctx.ratio;
      ctx.bubblePointerEvent<PointerScrollEvent>(
        ({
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
        },
        (detector, event) => detector.onPointerScroll?.call(event),
      );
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
    required Ref<Map<int, int>> activeTapTargetFiberIds,
    required Ref<Set<int>> pressedRef,
    required void Function(Set<int>) setGlobalPressedFibers,
  }) {
    ctx.bubblePointerEvent<PointerUpEvent>(
      PointerUpEvent.new,
      (detector, event) => detector.onPointerUp?.call(event),
    );

    final tapTargetId = activeTapTargetFiberIds.value.remove(ctx.pointer);
    if (tapTargetId != null) {
      final targetFiber = findFiberWithId(
          view.renderer.reconciler.rootFiber, tapTargetId);
      if (targetFiber != null &&
          targetFiber.component is GestureDetector) {
        final detector = targetFiber.component as GestureDetector;
        final event = PointerUpEvent(
          position: ctx.logicalOffset,
          localPosition: ctx.getLocalPositionForFiber(targetFiber),
          pointer: ctx.pointer,
          timeStamp: ctx.timeStamp,
          change: ctx.change,
          kind: ctx.kind,
        );
        if (ctx.hitFiberIds.contains(tapTargetId)) {
          detector.onTapUp?.call(event);
          detector.onTap?.call();
        } else {
          detector.onTapCancel?.call();
        }
      }
    }

    final newPressed = pressedRef.value.difference(ctx.hitFiberIds);
    setGlobalPressedFibers(newPressed);
  }

  void _handlePointerCancel(
    _PointerEventContext ctx, {
    required Ref<Map<int, int>> activeTapTargetFiberIds,
    required Ref<Set<int>> pressedRef,
    required void Function(Set<int>) setGlobalPressedFibers,
  }) {
    final tapTargetId = activeTapTargetFiberIds.value.remove(ctx.pointer);
    if (tapTargetId != null) {
      final targetFiber = findFiberWithId(
          view.renderer.reconciler.rootFiber, tapTargetId);
      if (targetFiber != null &&
          targetFiber.component is GestureDetector) {
        final detector = targetFiber.component as GestureDetector;
        detector.onTapCancel?.call();
      }
    }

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
    for (final entry in hitPath) {
      if (entry.layout.fiber == fiber) {
        return entry.localPosition;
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
    }) eventCreator,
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
