import 'dart:ui' as ui;
import 'package:reactor_core/reactor_core.dart' hide Key;
import 'package:vector_math/vector_math_64.dart';
import 'key.dart';
import 'timeline.dart';
import '../system/animation/easing.dart';
import '../system/animation/spring.dart';
import '../system/animation/registry.dart';
import '../system/animation/driver.dart';
import '../services/view.dart';
import '../builtins.dart';
import 'transform.dart';
import 'opacity.dart';
import 'render.dart';

/// Configuration for an animation transition.
class Transition {
  final Duration duration;
  final Easing easing;
  final Spring?
  spring; // If non-null, uses spring physics instead of duration/easing

  const Transition({
    this.duration = const Duration(milliseconds: 300),
    this.easing = Easing.cubicOut,
    this.spring,
  });

  Transition.spring({
    double stiffness = 100.0,
    double damping = 15.0,
    double mass = 1.0,
    Spring? preset,
  }) : duration = Duration.zero,
       easing = Easing.linear,
       spring =
           preset ?? Spring(stiffness: stiffness, damping: damping, mass: mass);

  /// Preset transition using the wobbly spring physics.
  static const Transition wobbly = Transition(
    duration: Duration.zero,
    easing: Easing.linear,
    spring: Spring.wobbly,
  );

  /// Preset transition using the gentle spring physics.
  static const Transition gentle = Transition(
    duration: Duration.zero,
    easing: Easing.linear,
    spring: Spring.gentle,
  );

  /// Preset transition using the stiff spring physics.
  static const Transition stiff = Transition(
    duration: Duration.zero,
    easing: Easing.linear,
    spring: Spring.stiff,
  );

  /// Preset transition using the slow spring physics.
  static const Transition slow = Transition(
    duration: Duration.zero,
    easing: Easing.linear,
    spring: Spring.slow,
  );

  /// Preset transition using linear easing (300ms).
  static const Transition linearPreset = Transition(
    duration: Duration(milliseconds: 300),
    easing: Easing.linear,
  );

  /// Preset transition using ease-in easing (300ms).
  static const Transition easeInPreset = Transition(
    duration: Duration(milliseconds: 300),
    easing: Easing.cubicIn,
  );

  /// Preset transition using ease-out easing (300ms).
  static const Transition easeOutPreset = Transition(
    duration: Duration(milliseconds: 300),
    easing: Easing.cubicOut,
  );

  /// Preset transition using ease-in-out easing (300ms).
  static const Transition easeInOutPreset = Transition(
    duration: Duration(milliseconds: 300),
    easing: Easing.cubicInOut,
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Transition) return false;
    return other.duration == duration &&
        other.easing == easing &&
        other.spring == spring;
  }

  @override
  int get hashCode => Object.hash(duration, easing, spring);
}

/// A bag of targets and current animated values.
class MotionProps {
  final double? x;
  final double? y;
  final double? z;
  final double? scale;
  final double? scaleX;
  final double? scaleY;
  final double? rotate; // rotateZ alias
  final double? rotateX;
  final double? rotateY;
  final double? rotateZ;
  final double? opacity;
  final double? width;
  final double? height;

  const MotionProps({
    this.x,
    this.y,
    this.z,
    this.scale,
    this.scaleX,
    this.scaleY,
    this.rotate,
    this.rotateX,
    this.rotateY,
    this.rotateZ,
    this.opacity,
    this.width,
    this.height,
  });

  const MotionProps.x(double value) : this(x: value);
  const MotionProps.y(double value) : this(y: value);
  const MotionProps.z(double value) : this(z: value);
  const MotionProps.scale(double value) : this(scale: value);
  const MotionProps.scaleX(double value) : this(scaleX: value);
  const MotionProps.scaleY(double value) : this(scaleY: value);
  const MotionProps.rotate(double value) : this(rotate: value);
  const MotionProps.rotateX(double value) : this(rotateX: value);
  const MotionProps.rotateY(double value) : this(rotateY: value);
  const MotionProps.rotateZ(double value) : this(rotateZ: value);
  const MotionProps.opacity(double value) : this(opacity: value);
  const MotionProps.width(double value) : this(width: value);
  const MotionProps.height(double value) : this(height: value);
  const MotionProps.xy(double x, double y) : this(x: x, y: y);
  const MotionProps.size(double width, double height)
    : this(width: width, height: height);

  static const MotionProps empty = MotionProps();
  static const MotionProps identity = MotionProps(
    x: 0.0,
    y: 0.0,
    z: 0.0,
    scale: 1.0,
    scaleX: 1.0,
    scaleY: 1.0,
    rotate: 0.0,
    rotateX: 0.0,
    rotateY: 0.0,
    rotateZ: 0.0,
    opacity: 1.0,
  );

  MotionProps copyWith({
    double? x,
    double? y,
    double? z,
    double? scale,
    double? scaleX,
    double? scaleY,
    double? rotate,
    double? rotateX,
    double? rotateY,
    double? rotateZ,
    double? opacity,
    double? width,
    double? height,
  }) {
    return MotionProps(
      x: x ?? this.x,
      y: y ?? this.y,
      z: z ?? this.z,
      scale: scale ?? this.scale,
      scaleX: scaleX ?? this.scaleX,
      scaleY: scaleY ?? this.scaleY,
      rotate: rotate ?? this.rotate,
      rotateX: rotateX ?? this.rotateX,
      rotateY: rotateY ?? this.rotateY,
      rotateZ: rotateZ ?? this.rotateZ,
      opacity: opacity ?? this.opacity,
      width: width ?? this.width,
      height: height ?? this.height,
    );
  }

  /// Interpolates between this and another [MotionProps].
  MotionProps lerp(MotionProps other, double t, Easing easing) {
    final solvedT = easing.solve(t);
    double? lerpField(double? start, double? end) {
      if (start == null && end == null) return null;
      final s = start ?? 0.0;
      final e = end ?? 0.0;
      return s + (e - s) * solvedT;
    }

    return MotionProps(
      x: lerpField(x, other.x),
      y: lerpField(y, other.y),
      z: lerpField(z, other.z),
      scale: lerpField(scale, other.scale),
      scaleX: lerpField(scaleX, other.scaleX),
      scaleY: lerpField(scaleY, other.scaleY),
      rotate: lerpField(rotate ?? rotateZ, other.rotate ?? other.rotateZ),
      rotateX: lerpField(rotateX, other.rotateX),
      rotateY: lerpField(rotateY, other.rotateY),
      rotateZ: lerpField(rotate ?? rotateZ, other.rotate ?? other.rotateZ),
      opacity: lerpField(opacity, other.opacity),
      width: lerpField(width, other.width),
      height: lerpField(height, other.height),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! MotionProps) return false;
    return other.x == x &&
        other.y == y &&
        other.z == z &&
        other.scale == scale &&
        other.scaleX == scaleX &&
        other.scaleY == scaleY &&
        other.rotate == rotate &&
        other.rotateX == rotateX &&
        other.rotateY == rotateY &&
        other.rotateZ == rotateZ &&
        other.opacity == opacity &&
        other.width == width &&
        other.height == height;
  }

  @override
  int get hashCode => Object.hash(
    x,
    y,
    z,
    scale,
    scaleX,
    scaleY,
    rotate,
    rotateX,
    rotateY,
    rotateZ,
    opacity,
    width,
    height,
  );

  @override
  String toString() =>
      'MotionProps(x: $x, y: $y, z: $z, scale: $scale, scaleX: $scaleX, '
      'scaleY: $scaleY, rotateZ: ${rotateZ ?? rotate}, opacity: $opacity, '
      'width: $width, height: $height)';
}

/// A global cache using Expando to map a Layout tree to its computed fiber
/// offsets and sizes.
final _offsetsCache = Expando<Map<IFiber, _Geom>>();

class _Geom {
  final ui.Offset globalOffset;
  final ui.Size size;
  const _Geom(this.globalOffset, this.size);
}

Map<IFiber, _Geom> _getOrComputeOffsets(Layout rootLayout) {
  final cached = _offsetsCache[rootLayout];
  if (cached != null) {
    return cached;
  }

  final anchorOffsets = <IFiber, _Geom>{};
  void walk(Layout node, ui.Offset accumulatedOffset) {
    final globalOffset = accumulatedOffset + node.offset;
    final fiber = node.fiber;

    if (fiber != null) {
      // Walk up parent chain to propagate coordinates to logical parents
      IFiber? current = fiber;
      while (current != null) {
        if (anchorOffsets.containsKey(current)) {
          break;
        }
        anchorOffsets[current] = _Geom(globalOffset, node.size);
        current = (current as Fiber).parent;
      }
    }

    final children = node.children;
    if (children != null) {
      for (final child in children) {
        walk(child, globalOffset);
      }
    }
  }

  walk(rootLayout, ui.Offset.zero);
  _offsetsCache[rootLayout] = anchorOffsets;
  return anchorOffsets;
}

/// A component that applies animated transformations to its child.
class Motion extends Component {
  final Component child;
  final bool layout;
  final bool loop;
  final bool alternate;

  final Alignment? alignment;
  final ui.Offset? origin;

  // Target states
  final MotionProps? initial;
  final MotionProps? animate;
  final Transition? transition;

  const Motion({
    Key? key,
    required this.child,
    this.layout = false,
    this.loop = false,
    this.alternate = false,
    this.alignment = Alignment.center,
    this.origin,
    this.initial,
    this.animate,
    this.transition,
  }) : super(key: key);

  @override
  get props => (
    child,
    layout,
    alignment,
    origin,
    initial,
    animate,
    transition,
    loop,
    alternate,
  );

  @override
  Iterable<Component>? render() {
    final driver = useContext(motionDriverContext);
    final registry = useContext(motionRegistryContext);
    final view = useContext(viewContext);
    final timelineProgress = useContext(timelineProgressContext);
    final fiber = useFiber() as Fiber;

    // The current state of the animated properties
    final (current, setCurrent) = useState<MotionProps>(
      initial ?? animate ?? const MotionProps(),
    );

    // Keep references to target, start, and velocities
    final targetRef = useRef<MotionProps?>(null);
    final startRef = useRef<MotionProps>(current);
    final velocitiesRef = useRef<Map<String, double>>({});
    final lastElapsedRef = useRef<Duration?>(null);
    final tickerRef = useRef<MotionTicker?>(null);

    // Handle GlobalKey registration and SET
    final activeKey = key is Key ? key as Key : null;
    final timelineRegistry = useContext(timelineRegistryContext);

    // Register key in TimelineRegistry if available
    useResource((dispose) {
      if (timelineRegistry != null && activeKey != null) {
        timelineRegistry.register(activeKey);
        dispose(() {
          timelineRegistry.unregister(activeKey);
        });
      }
      return null;
    }, [timelineRegistry, activeKey]);

    useResource((dispose) {
      if (registry != null && activeKey is GlobalKey) {
        registry.register(activeKey, fiber);

        // Check for cached ghost snapshot to play Shared Element Transition
        final snapshot = registry.getSnapshot(activeKey);
        if (snapshot != null && view != null) {
          // Clear snapshot since we are consuming it
          registry.clearSnapshot(activeKey);

          // Resolve final layout geometry on the next post-frame pass
          view.renderer.host.addPostFrameCallback(() {
            final currentLayout = view.layout;
            if (currentLayout != null) {
              final offsets = _getOrComputeOffsets(currentLayout);
              final geom = offsets[fiber];
              if (geom != null) {
                final targetRect = geom.globalOffset & geom.size;
                final ghostRect = snapshot.globalBounds;

                // Target is (0, 0) relative to target layout slot
                final initialX = ghostRect.left - targetRect.left;
                final initialY = ghostRect.top - targetRect.top;
                final initialW = ghostRect.width;
                final initialH = ghostRect.height;

                final startState = MotionProps(
                  x: initialX,
                  y: initialY,
                  width: initialW,
                  height: initialH,
                  opacity: snapshot.opacity,
                );

                // Set our start state and animate to target
                startRef.value = startState;
                setCurrent(startState);

                // Start transition
                if (driver != null) {
                  _startTicker(
                    driver: driver,
                    tickerRef: tickerRef,
                    target: animate ?? const MotionProps(),
                    start: startState,
                    transition: transition ?? const Transition(),
                    velocities: velocitiesRef,
                    lastElapsedRef: lastElapsedRef,
                    setCurrent: setCurrent,
                    loop: loop,
                    alternate: alternate,
                  );
                }
              }
            }
          });
        }

        dispose(() {
          registry.unregister(activeKey, fiber);

          // Save coordinate snapshot on unmount
          final currentLayout = view?.layout;
          if (currentLayout != null) {
            final offsets = _getOrComputeOffsets(currentLayout);
            final geom = offsets[fiber];
            if (geom != null) {
              registry.saveSnapshot(
                activeKey,
                MotionSnapshot(
                  globalBounds: geom.globalOffset & geom.size,
                  opacity: current.opacity ?? 1.0,
                  timestamp: DateTime.now(),
                ),
              );
            }
          }

          // Stop active ticker
          if (driver != null && tickerRef.value != null) {
            driver.removeTicker(tickerRef.value!);
            tickerRef.value = null;
          }
        });
      } else {
        dispose(() {
          if (driver != null && tickerRef.value != null) {
            driver.removeTicker(tickerRef.value!);
            tickerRef.value = null;
          }
        });
      }
      return null;
    }, [registry, activeKey, view, driver]);

    final lastLoopRef = useRef(loop);
    final lastAlternateRef = useRef(alternate);

    // Handle implicit local transitions
    useEffect(
      () {
        final target = animate;
        if (target == null) return null;

        // Check if controlled by timeline
        if (activeKey != null && timelineProgress.containsKey(activeKey)) {
          return null;
        }

        final loopChanged = lastLoopRef.value != loop;
        final alternateChanged = lastAlternateRef.value != alternate;
        final targetChanged = targetRef.value != target;
        final isTickerNull = tickerRef.value == null;

        lastLoopRef.value = loop;
        lastAlternateRef.value = alternate;

        final needsStart =
            targetChanged || loopChanged || alternateChanged || isTickerNull;
        if (needsStart) {
          targetRef.value = target;
          startRef.value = current;

          if (driver != null) {
            _startTicker(
              driver: driver,
              tickerRef: tickerRef,
              target: target,
              start: current,
              transition: transition ?? const Transition(),
              velocities: velocitiesRef,
              lastElapsedRef: lastElapsedRef,
              setCurrent: setCurrent,
              loop: loop,
              alternate: alternate,
              initial: initial,
            );
          }
        }
        return null;
      },
      [
        animate,
        driver,
        transition,
        timelineProgress,
        activeKey,
        loop,
        alternate,
      ],
    );

    final timelineProps = (activeKey != null)
        ? timelineProgress[activeKey]
        : null;

    final double? x = timelineProps?.x ?? current.x;
    final double? y = timelineProps?.y ?? current.y;
    final double? z = timelineProps?.z ?? current.z;
    final double? scale = timelineProps?.scale ?? current.scale;
    final double? scaleX = timelineProps?.scaleX ?? current.scaleX;
    final double? scaleY = timelineProps?.scaleY ?? current.scaleY;
    final double? rotateX = timelineProps?.rotateX ?? current.rotateX;
    final double? rotateY = timelineProps?.rotateY ?? current.rotateY;
    final double? rotateZ =
        (timelineProps?.rotateZ ?? timelineProps?.rotate) ??
        (current.rotateZ ?? current.rotate);
    final double? opacity = timelineProps?.opacity ?? current.opacity;
    final double? width = timelineProps?.width ?? current.width;
    final double? height = timelineProps?.height ?? current.height;

    Component wrapped = child;

    // Apply layout-time offsets/sizes if layout is true
    if (layout) {
      wrapped = Render(
        child: wrapped,
        measure: (children) {
          if (children.isEmpty) return const Layout(size: ui.Size.zero);
          final childLayout = children.first;
          final animX = x ?? 0.0;
          final animY = y ?? 0.0;
          final animW = width ?? childLayout.size.width;
          final animH = height ?? childLayout.size.height;
          return childLayout.copyWith(
            offset: childLayout.offset + ui.Offset(animX, animY),
            size: ui.Size(animW, animH),
          );
        },
      );
    } else {
      // Apply Render-time transforms
      final transformMatrix = Matrix4.identity();
      bool hasTransform = false;

      if (x != null || y != null || z != null) {
        final tx = x ?? 0.0;
        final ty = y ?? 0.0;
        final tz = z ?? 0.0;
        if (tx != 0.0 || ty != 0.0 || tz != 0.0) {
          transformMatrix.translateByDouble(tx, ty, tz, 1.0);
          hasTransform = true;
        }
      }
      if (rotateX != null && rotateX != 0.0) {
        transformMatrix.rotateX(rotateX);
        hasTransform = true;
      }
      if (rotateY != null && rotateY != 0.0) {
        transformMatrix.rotateY(rotateY);
        hasTransform = true;
      }
      if (rotateZ != null && rotateZ != 0.0) {
        transformMatrix.rotateZ(rotateZ);
        hasTransform = true;
      }
      if (scale != null && scale != 1.0) {
        transformMatrix.scaleByDouble(scale, scale, 1.0, 1.0);
        hasTransform = true;
      } else if ((scaleX != null && scaleX != 1.0) ||
          (scaleY != null && scaleY != 1.0)) {
        transformMatrix.scaleByDouble(scaleX ?? 1.0, scaleY ?? 1.0, 1.0, 1.0);
        hasTransform = true;
      }

      if (hasTransform) {
        wrapped = Transform(
          alignment: alignment,
          origin: origin,
          transform: transformMatrix,
          child: wrapped,
        );
      }
    }

    if (opacity != null && opacity != 1.0) {
      wrapped = Opacity(opacity: opacity, child: wrapped);
    }

    return [wrapped];
  }
}

void _startTicker({
  required MotionDriver driver,
  required Ref<MotionTicker?> tickerRef,
  required MotionProps target,
  required MotionProps start,
  required Transition transition,
  required Ref<Map<String, double>> velocities,
  required Ref<Duration?> lastElapsedRef,
  required void Function(MotionProps) setCurrent,
  bool loop = false,
  bool alternate = false,
  MotionProps? initial,
}) {
  // If there is an active ticker, remove it first
  if (tickerRef.value != null) {
    driver.removeTicker(tickerRef.value!);
  }

  lastElapsedRef.value = driver.currentElapsed;

  final activeTicker = _MotionTickerImpl(
    start: start,
    target: target,
    transition: transition,
    velocities: velocities.value,
    lastElapsedRef: lastElapsedRef,
    setCurrent: setCurrent,
    loop: loop,
    alternate: alternate,
    initial: initial,
    onSettle: () {
      if (tickerRef.value != null) {
        driver.removeTicker(tickerRef.value!);
        tickerRef.value = null;
      }
    },
  );

  tickerRef.value = activeTicker;
  driver.addTicker(activeTicker);
}

class _MotionTickerImpl implements MotionTicker {
  MotionProps _start;
  MotionProps _target;
  final MotionProps _originalStart;
  final MotionProps _originalTarget;
  final Transition transition;
  final Map<String, double> velocities;
  final Ref<Duration?> lastElapsedRef;
  final void Function(MotionProps) setCurrent;
  final void Function() onSettle;
  final bool loop;
  final bool alternate;
  Duration _tickerElapsed = Duration.zero;

  _MotionTickerImpl({
    required MotionProps start,
    required MotionProps target,
    required this.transition,
    required this.velocities,
    required this.lastElapsedRef,
    required this.setCurrent,
    required this.onSettle,
    this.loop = false,
    this.alternate = false,
    MotionProps? initial,
  }) : _start = start,
       _target = target,
       _originalStart = initial ?? start,
       _originalTarget = target,
       currentSolverProps = start;

  MotionProps currentSolverProps;

  @override
  void tick(Duration elapsed) {
    final lastElapsed = lastElapsedRef.value;
    lastElapsedRef.value = elapsed;

    if (lastElapsed == null) {
      // First tick
      return;
    }

    final double dt = (elapsed - lastElapsed).inMicroseconds / 1e6;
    if (dt <= 0.0) return;
    _tickerElapsed += elapsed - lastElapsed;

    final spring = transition.spring;
    if (spring != null) {
      // Physics spring solver
      bool allSettled = true;

      double solveField(double? startVal, double? targetVal, String key) {
        if (targetVal == null) return startVal ?? 0.0;
        final currentVal = startVal ?? 0.0;
        final vel = velocities[key] ?? 0.0;

        final (nextPos, nextVel) = spring.solve(
          dt: dt,
          current: currentVal,
          velocity: vel,
          target: targetVal,
        );

        velocities[key] = nextVel;

        final distance = (nextPos - targetVal).abs();
        if (distance >= 1e-3 || nextVel.abs() >= 1e-2) {
          allSettled = false;
        }
        return nextPos;
      }

      double? solveProp(double? Function(MotionProps) getField, String key) {
        final targetVal = getField(_target);
        if (targetVal == null) return null;
        return solveField(getField(currentSolverProps), targetVal, key);
      }

      final nextX = solveProp((p) => p.x, 'x');
      final nextY = solveProp((p) => p.y, 'y');
      final nextZ = solveProp((p) => p.z, 'z');
      final nextScale = solveProp((p) => p.scale, 'scale');
      final nextScaleX = solveProp((p) => p.scaleX, 'scaleX');
      final nextScaleY = solveProp((p) => p.scaleY, 'scaleY');
      final nextRotateX = solveProp((p) => p.rotateX, 'rotateX');
      final nextRotateY = solveProp((p) => p.rotateY, 'rotateY');
      final nextRotateZ = solveProp((p) => p.rotateZ, 'rotateZ');
      final nextOpacity = solveProp((p) => p.opacity, 'opacity');
      final nextWidth = solveProp((p) => p.width, 'width');
      final nextHeight = solveProp((p) => p.height, 'height');

      final nextProps = MotionProps(
        x: nextX,
        y: nextY,
        z: nextZ,
        scale: nextScale,
        scaleX: nextScaleX,
        scaleY: nextScaleY,
        rotateX: nextRotateX,
        rotateY: nextRotateY,
        rotateZ: nextRotateZ,
        opacity: nextOpacity,
        width: nextWidth,
        height: nextHeight,
      );

      currentSolverProps = nextProps;
      setCurrent(nextProps);

      if (allSettled) {
        if (loop) {
          _tickerElapsed = Duration.zero;
          velocities.clear();
          if (alternate) {
            if (_target == _originalTarget) {
              _start = _originalTarget;
              _target = _originalStart;
            } else {
              _start = _originalStart;
              _target = _originalTarget;
            }
          } else {
            _start = _originalStart;
            _target = _originalTarget;
          }
          currentSolverProps = _start;
          setCurrent(_start);
        } else {
          setCurrent(_target);
          onSettle();
        }
      }
    } else {
      // Easing tween solver
      final totalMs = transition.duration.inMicroseconds;
      if (totalMs == 0) {
        setCurrent(_target);
        onSettle();
        return;
      }

      final progress = _tickerElapsed.inMicroseconds / totalMs;
      if (progress >= 1.0) {
        if (loop) {
          _tickerElapsed = Duration.zero;
          if (alternate) {
            if (_target == _originalTarget) {
              _start = _originalTarget;
              _target = _originalStart;
            } else {
              _start = _originalStart;
              _target = _originalTarget;
            }
          } else {
            _start = _originalStart;
            _target = _originalTarget;
          }
          currentSolverProps = _start;
          setCurrent(_start);
        } else {
          setCurrent(_target);
          onSettle();
        }
      } else {
        final nextProps = _start.lerp(_target, progress, transition.easing);
        currentSolverProps = nextProps;
        setCurrent(nextProps);
      }
    }
  }
}
