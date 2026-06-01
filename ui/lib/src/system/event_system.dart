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

        final Duration timeStamp = data.timeStamp;
        final int pointer = data.device;
        final ui.PointerChange change = data.change;
        final ui.PointerDeviceKind kind = data.kind;

        // Helper to calculate localPosition relative to the layout bounds that
        // corresponds to a fiber
        ui.Offset getLocalPositionForFiber(IFiber fiber) {
          for (final entry in hitPath) {
            if (entry.layout.fiber == fiber) {
              return entry.localPosition;
            }
          }
          return logicalOffset; // fallback
        }

        // A helper to bubble pointer events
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

        // Helper to check set equality
        bool setEquals<E>(Set<E> a, Set<E> b) {
          if (a.length != b.length) return false;
          return a.containsAll(b);
        }

        // 3. Process pointer change cases
        if (change == ui.PointerChange.down) {
          // Down Event
          bubblePointerEvent<PointerDownEvent>(
            PointerDownEvent.new,
            (detector, event) => detector.onPointerDown?.call(event),
          );

          // Tap initiator setup
          // Locate innermost GestureDetector that wants onTap or onTapDown
          GestureDetector? tapDetector;
          int? tapTargetId;
          for (final f in hitFibers) {
            final comp = f.component;
            if (comp is GestureDetector &&
                (comp.onTap != null || comp.onTapDown != null)) {
              tapDetector = comp;
              tapTargetId = f.id;
              break;
            }
          }

          if (tapDetector != null && tapTargetId != null) {
            activeTapTargetFiberIds.value[pointer] = tapTargetId;
            final targetFiber = findFiberWithId(
                view.renderer.reconciler.rootFiber, tapTargetId);
            if (targetFiber != null) {
              final event = PointerDownEvent(
                position: logicalOffset,
                localPosition: getLocalPositionForFiber(targetFiber),
                pointer: pointer,
                timeStamp: timeStamp,
                change: change,
                kind: kind,
              );
              tapDetector.onTapDown?.call(event);
            }
          }

          // Update pressed context state
          final newPressed = pressedRef.value.union({
            for (final f in hitFibers) f.id
          });
          setGlobalPressedFibers(newPressed);
        } else if (change == ui.PointerChange.move ||
            change == ui.PointerChange.hover) {
          // Hover enter/exit tracking
          final oldHovered =
              hoveredFiberIdsByPointer.value[pointer] ?? const <int>{};
          final newHovered = hitFiberIds;

          // Exited fibers (present in old but not new)
          final exited = oldHovered.difference(newHovered);
          for (final id in exited) {
            final targetFiber =
                findFiberWithId(view.renderer.reconciler.rootFiber, id);
            if (targetFiber != null &&
                targetFiber.component is GestureDetector) {
              final detector = targetFiber.component as GestureDetector;
              detector.onPointerExit?.call(PointerExitEvent(
                position: logicalOffset,
                localPosition: logicalOffset,
                pointer: pointer,
                timeStamp: timeStamp,
                change: change,
                kind: kind,
              ));
            }
          }

          // Entered fibers (present in new but not old)
          final entered = newHovered.difference(oldHovered);
          for (final id in entered) {
            final targetFiber =
                findFiberWithId(view.renderer.reconciler.rootFiber, id);
            if (targetFiber != null &&
                targetFiber.component is GestureDetector) {
              final detector = targetFiber.component as GestureDetector;
              detector.onPointerEnter?.call(PointerEnterEvent(
                position: logicalOffset,
                localPosition: getLocalPositionForFiber(targetFiber),
                pointer: pointer,
                timeStamp: timeStamp,
                change: change,
                kind: kind,
              ));
            }
          }

          hoveredFiberIdsByPointer.value[pointer] = newHovered;

          // Update global hover set and context
          final allHovered = <int>{};
          for (final set in hoveredFiberIdsByPointer.value.values) {
            allHovered.addAll(set);
          }
          if (!setEquals(hoveredRef.value, allHovered)) {
            setGlobalHoveredFibers(allHovered);
          }

          if (data.signalKind == ui.PointerSignalKind.scroll) {
            // Scroll signal
            final scrollDelta =
                ui.Offset(data.scrollDeltaX, data.scrollDeltaY) / ratio;
            bubblePointerEvent<PointerScrollEvent>(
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
            // Move / Hover Event
            bubblePointerEvent<PointerMoveEvent>(
              PointerMoveEvent.new,
              (detector, event) => detector.onPointerMove?.call(event),
            );
            bubblePointerEvent<PointerHoverEvent>(
              PointerHoverEvent.new,
              (detector, event) => detector.onPointerHover?.call(event),
            );
          }
        } else if (change == ui.PointerChange.up) {
          // Up Event
          bubblePointerEvent<PointerUpEvent>(
            PointerUpEvent.new,
            (detector, event) => detector.onPointerUp?.call(event),
          );

          // Tap completion checking
          final tapTargetId = activeTapTargetFiberIds.value.remove(pointer);
          if (tapTargetId != null) {
            final targetFiber = findFiberWithId(
                view.renderer.reconciler.rootFiber, tapTargetId);
            if (targetFiber != null &&
                targetFiber.component is GestureDetector) {
              final detector = targetFiber.component as GestureDetector;
              final event = PointerUpEvent(
                position: logicalOffset,
                localPosition: getLocalPositionForFiber(targetFiber),
                pointer: pointer,
                timeStamp: timeStamp,
                change: change,
                kind: kind,
              );
              if (hitFiberIds.contains(tapTargetId)) {
                // Released inside bounds!
                detector.onTapUp?.call(event);
                detector.onTap?.call();
              } else {
                // Released outside bounds!
                detector.onTapCancel?.call();
              }
            }
          }

          // Update pressed context state
          final newPressed = pressedRef.value.difference(hitFiberIds);
          setGlobalPressedFibers(newPressed);
        } else if (change == ui.PointerChange.cancel) {
          // Cancel Event
          final tapTargetId = activeTapTargetFiberIds.value.remove(pointer);
          if (tapTargetId != null) {
            final targetFiber = findFiberWithId(
                view.renderer.reconciler.rootFiber, tapTargetId);
            if (targetFiber != null &&
                targetFiber.component is GestureDetector) {
              final detector = targetFiber.component as GestureDetector;
              detector.onTapCancel?.call();
            }
          }

          // Update pressed context state
          final newPressed = pressedRef.value.difference(hitFiberIds);
          setGlobalPressedFibers(newPressed);
        }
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
}
