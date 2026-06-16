import 'dart:math' as math;
import 'package:reactor_core/reactor_core.dart' hide Key;
import 'key.dart';
import 'motion.dart';
import '../system/animation/easing.dart';
import '../system/animation/spring.dart';
import '../system/animation/driver.dart';

/// Context for passing compiled timeline motion properties down.
final timelineProgressContext = createContext<Map<Key, MotionProps>>(
  const {},
  'TimelineProgressContext',
);

class TimelineRegistry {
  final Set<Key> keys = {};
  final List<void Function()> _listeners = [];

  void register(Key key) {
    if (keys.add(key)) {
      _notify();
    }
  }

  void unregister(Key key) {
    if (keys.remove(key)) {
      _notify();
    }
  }

  void addListener(void Function() listener) {
    _listeners.add(listener);
  }

  void removeListener(void Function() listener) {
    _listeners.remove(listener);
  }

  void _notify() {
    for (final listener in List.from(_listeners)) {
      listener();
    }
  }
}

final timelineRegistryContext = createContext<TimelineRegistry?>(
  null,
  'TimelineRegistry',
);

/// Defines the scheduling offset for a timeline step.
sealed class TimelineOffset {
  const TimelineOffset();
  const factory TimelineOffset.absolute(int ms) = AbsoluteTimelineOffset;
  const factory TimelineOffset.relative(int ms) = RelativeTimelineOffset;
  const factory TimelineOffset.sequence() = SequenceTimelineOffset;
}

class AbsoluteTimelineOffset extends TimelineOffset {
  final int ms;
  const AbsoluteTimelineOffset(this.ms);
}

class RelativeTimelineOffset extends TimelineOffset {
  final int ms;
  const RelativeTimelineOffset(this.ms);
}

class SequenceTimelineOffset extends TimelineOffset {
  const SequenceTimelineOffset();
}

class TimelineStep<K> {
  final K key;
  final MotionProps target;
  final Transition transition;
  final TimelineOffset offset;

  const TimelineStep({
    required this.key,
    required this.target,
    required this.transition,
    required this.offset,
  });
}

class TimelineStaggerStep {
  final String prefix;
  final MotionProps target;
  final int intervalMs;
  final Transition transition;
  final TimelineOffset offset;

  const TimelineStaggerStep({
    required this.prefix,
    required this.target,
    required this.intervalMs,
    required this.transition,
    required this.offset,
  });
}

class TimelineSequence<K> {
  final List<dynamic> steps = [];

  TimelineSequence<K> add(
    K key, {
    MotionProps? target,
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
    Duration duration = const Duration(milliseconds: 300),
    Easing easing = Easing.cubicOut,
    Spring? spring,
    TimelineOffset offset = const SequenceTimelineOffset(),
  }) {
    final baseTarget = target ?? const MotionProps();
    final resolvedTarget = baseTarget.copyWith(
      x: x,
      y: y,
      z: z,
      scale: scale,
      scaleX: scaleX,
      scaleY: scaleY,
      rotate: rotate ?? rotateZ,
      rotateX: rotateX,
      rotateY: rotateY,
      rotateZ: rotate ?? rotateZ,
      opacity: opacity,
      width: width,
      height: height,
    );

    steps.add(
      TimelineStep<K>(
        key: key,
        target: resolvedTarget,
        transition: Transition(
          duration: duration,
          easing: easing,
          spring: spring,
        ),
        offset: offset,
      ),
    );
    return this;
  }

  TimelineSequence<K> stagger(
    String prefix, {
    MotionProps? target,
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
    int intervalMs = 100,
    Duration duration = const Duration(milliseconds: 300),
    Easing easing = Easing.cubicOut,
    Spring? spring,
    TimelineOffset offset = const SequenceTimelineOffset(),
  }) {
    final baseTarget = target ?? const MotionProps();
    final resolvedTarget = baseTarget.copyWith(
      x: x,
      y: y,
      z: z,
      scale: scale,
      scaleX: scaleX,
      scaleY: scaleY,
      rotate: rotate ?? rotateZ,
      rotateX: rotateX,
      rotateY: rotateY,
      rotateZ: rotate ?? rotateZ,
      opacity: opacity,
      width: width,
      height: height,
    );

    steps.add(
      TimelineStaggerStep(
        prefix: prefix,
        target: resolvedTarget,
        intervalMs: intervalMs,
        transition: Transition(
          duration: duration,
          easing: easing,
          spring: spring,
        ),
        offset: offset,
      ),
    );
    return this;
  }
}

class ScheduledPropAnimation {
  final double? startVal;
  final double targetVal;
  final int startTimeMs;
  final int endTimeMs;
  final Transition transition;

  const ScheduledPropAnimation({
    required this.startVal,
    required this.targetVal,
    required this.startTimeMs,
    required this.endTimeMs,
    required this.transition,
  });

  double solve(double currentVal, int timeMs) {
    if (timeMs >= endTimeMs) return targetVal;
    if (timeMs <= startTimeMs) return startVal ?? currentVal;

    final spring = transition.spring;
    if (spring != null) {
      final tSec = (timeMs - startTimeMs) / 1000.0;
      final (pos, _) = spring.solve(
        dt: tSec,
        current: startVal ?? 0.0,
        velocity: 0.0,
        target: targetVal,
      );
      return pos;
    } else {
      final progress = (timeMs - startTimeMs) / (endTimeMs - startTimeMs);
      final solvedT = transition.easing.solve(progress);
      final s = startVal ?? currentVal;
      return s + (targetVal - s) * solvedT;
    }
  }
}

class TimelineSpec<K> {
  final Map<K, Map<String, List<ScheduledPropAnimation>>> keyAnimations;
  final int durationMs;

  const TimelineSpec({required this.keyAnimations, required this.durationMs});
}

TimelineSpec<K> compileTimelineSpec<K>(
  TimelineSequence<K> sequence,
  List<K> gatheredKeys,
) {
  final Map<K, Map<String, List<ScheduledPropAnimation>>> keyAnimations = {};
  int previousStepEndMs = 0;

  for (final step in sequence.steps) {
    if (step is TimelineStep<K>) {
      final targetKey = step.key;
      final int startTimeMs = switch (step.offset) {
        AbsoluteTimelineOffset(:final ms) => ms,
        RelativeTimelineOffset(:final ms) => previousStepEndMs + ms,
        SequenceTimelineOffset() => previousStepEndMs,
      };

      final durationMs = step.transition.spring != null
          ? 1000
          : step.transition.duration.inMilliseconds;
      final endTimeMs = startTimeMs + durationMs;

      _addAnimForProps(
        keyAnimations,
        targetKey,
        step.target,
        step.transition,
        startTimeMs,
        endTimeMs,
      );
      previousStepEndMs = math.max(previousStepEndMs, endTimeMs);
    } else if (step is TimelineStaggerStep) {
      final matchedKeys = gatheredKeys.where((k) {
        final String val;
        if (k is ValueKey) {
          val = k.value.toString();
        } else if (k is Enum) {
          val = k.name;
        } else {
          val = k.toString();
        }
        return val.startsWith(step.prefix);
      }).toList();

      matchedKeys.sort((a, b) {
        final aVal = a is ValueKey
            ? a.value.toString()
            : (a is Enum ? a.name : a.toString());
        final bVal = b is ValueKey
            ? b.value.toString()
            : (b is Enum ? b.name : b.toString());
        return aVal.compareTo(bVal);
      });

      final int baseStartMs = switch (step.offset) {
        AbsoluteTimelineOffset(:final ms) => ms,
        RelativeTimelineOffset(:final ms) => previousStepEndMs + ms,
        SequenceTimelineOffset() => previousStepEndMs,
      };

      int maxEndMs = baseStartMs;
      for (int i = 0; i < matchedKeys.length; i++) {
        final key = matchedKeys[i];
        final startMs = baseStartMs + i * step.intervalMs;
        final durationMs = step.transition.spring != null
            ? 1000
            : step.transition.duration.inMilliseconds;
        final endMs = startMs + durationMs;

        _addAnimForProps(
          keyAnimations,
          key,
          step.target,
          step.transition,
          startMs,
          endMs,
        );
        maxEndMs = math.max(maxEndMs, endMs);
      }
      previousStepEndMs = math.max(previousStepEndMs, maxEndMs);
    }
  }

  return TimelineSpec<K>(
    keyAnimations: keyAnimations,
    durationMs: previousStepEndMs,
  );
}

void _addAnimForProps<K>(
  Map<K, Map<String, List<ScheduledPropAnimation>>> keyAnimations,
  K key,
  MotionProps props,
  Transition transition,
  int startMs,
  int endMs,
) {
  final propAnims = keyAnimations.putIfAbsent(key, () => {});

  void addField(double? val, String fieldName) {
    if (val == null) return;
    final anims = propAnims.putIfAbsent(fieldName, () => []);

    double? startVal;
    if (anims.isNotEmpty) {
      startVal = anims.last.targetVal;
    }

    anims.add(
      ScheduledPropAnimation(
        startVal: startVal,
        targetVal: val,
        startTimeMs: startMs,
        endTimeMs: endMs,
        transition: transition,
      ),
    );
  }

  addField(props.x, 'x');
  addField(props.y, 'y');
  addField(props.z, 'z');
  addField(props.scale, 'scale');
  addField(props.scaleX, 'scaleX');
  addField(props.scaleY, 'scaleY');
  addField(props.rotate, 'rotate');
  addField(props.rotateX, 'rotateX');
  addField(props.rotateY, 'rotateY');
  addField(props.rotateZ, 'rotateZ');
  addField(props.opacity, 'opacity');
  addField(props.width, 'width');
  addField(props.height, 'height');
  addField(props.pathLength, 'pathLength');
}

Map<K, MotionProps> evaluateTimelineSpec<K>(
  TimelineSpec<K> spec,
  int playheadMs,
) {
  final result = <K, MotionProps>{};

  for (final entry in spec.keyAnimations.entries) {
    final key = entry.key;
    final propAnims = entry.value;

    double? x, y, z, scale, scaleX, scaleY;
    double? rotate, rotateX, rotateY, rotateZ;
    double? opacity, width, height, pathLength;

    double? solveField(String fieldName) {
      final anims = propAnims[fieldName];
      if (anims == null || anims.isEmpty) return null;

      int activeIndex = -1;
      for (int i = 0; i < anims.length; i++) {
        if (playheadMs >= anims[i].startTimeMs) {
          activeIndex = i;
        }
      }

      final defaultValue = _getDefaultPropValue(fieldName);

      if (activeIndex == -1) {
        return anims.first.startVal ?? defaultValue;
      }

      final activeAnim = anims[activeIndex];
      final startVal =
          activeAnim.startVal ??
          (activeIndex > 0 ? anims[activeIndex - 1].targetVal : defaultValue);

      return activeAnim.solve(startVal, playheadMs);
    }

    x = solveField('x');
    y = solveField('y');
    z = solveField('z');
    scale = solveField('scale');
    scaleX = solveField('scaleX');
    scaleY = solveField('scaleY');
    rotate = solveField('rotate');
    rotateX = solveField('rotateX');
    rotateY = solveField('rotateY');
    rotateZ = solveField('rotateZ');
    opacity = solveField('opacity');
    width = solveField('width');
    height = solveField('height');
    pathLength = solveField('pathLength');

    result[key] = MotionProps(
      x: x,
      y: y,
      z: z,
      scale: scale,
      scaleX: scaleX,
      scaleY: scaleY,
      rotate: rotate,
      rotateX: rotateX,
      rotateY: rotateY,
      rotateZ: rotateZ,
      opacity: opacity,
      width: width,
      height: height,
      pathLength: pathLength,
    );
  }

  return result;
}

double _getDefaultPropValue(String fieldName) {
  switch (fieldName) {
    case 'scale':
    case 'scaleX':
    case 'scaleY':
    case 'opacity':
    case 'pathLength':
      return 1.0;
    default:
      return 0.0;
  }
}

/// A stateful animation controller that runs a timeline specification
/// and handles smooth transitions and interruptions.
class TimelinePlayer<K> {
  TimelineSpec<K>? _activeSpec;
  TimelineSpec<K>? _queuedSpec;
  int _playheadMs = 0;
  Map<K, MotionProps> _currentValues = const {};

  TimelinePlayer([Map<K, MotionProps>? initialValues]) {
    if (initialValues != null) {
      _currentValues = Map.from(initialValues);
    }
  }

  TimelineSpec<K>? get activeSpec => _activeSpec;
  int get playheadMs => _playheadMs;
  Map<K, MotionProps> get currentValues => _currentValues;

  void play(TimelineSpec<K> spec) {
    _activeSpec = spec;
    _queuedSpec = null;
    _playheadMs = 0;
    _currentValues = evaluateTimelineSpec(spec, 0);
  }

  void playSequence(TimelineSpec<K> first, TimelineSpec<K> second) {
    _activeSpec = first;
    _queuedSpec = second;
    _playheadMs = 0;
    _currentValues = evaluateTimelineSpec(first, 0);
  }

  void seek(int timeMs) {
    _playheadMs = timeMs;
    final active = _activeSpec;
    if (active != null) {
      _currentValues = evaluateTimelineSpec(active, _playheadMs);
    }
  }

  void tick(Duration dt, {bool loop = false}) {
    final active = _activeSpec;
    if (active == null) return;

    _playheadMs += dt.inMilliseconds;

    if (_queuedSpec != null && _playheadMs >= active.durationMs) {
      final excess = _playheadMs - active.durationMs;
      _activeSpec = _queuedSpec;
      _queuedSpec = null;
      _playheadMs = excess;
      _currentValues = evaluateTimelineSpec(_activeSpec!, _playheadMs);
    } else if (loop && active.durationMs > 0) {
      _playheadMs = (_playheadMs % active.durationMs).toInt();
      _currentValues = evaluateTimelineSpec(active, _playheadMs);
    } else {
      _currentValues = evaluateTimelineSpec(active, _playheadMs);
    }
  }

  void animateTo(TimelineSpec<K> targetSpec, {int transitionDurationMs = 200}) {
    if (_activeSpec == null || _currentValues.isEmpty) {
      play(targetSpec);
      return;
    }

    // Capture the current values as the starting point of the transition.
    final startValues = Map<K, MotionProps>.from(_currentValues);

    // Evaluate the target spec at t = 0 to see what its initial
    // target values are.
    final endValues = evaluateTimelineSpec(targetSpec, 0);

    // Compile a transient transition spec that tweens every property
    // from startValues to endValues.
    final Map<K, Map<String, List<ScheduledPropAnimation>>>
    transitionAnimations = {};

    for (final entry in startValues.entries) {
      final key = entry.key;
      final currentProps = entry.value;
      final targetProps = endValues[key] ?? const MotionProps();

      void addField(double? currentVal, double? targetVal, String fieldName) {
        if (currentVal == null && targetVal == null) return;
        final sVal = currentVal ?? 0.0;
        final tVal = targetVal ?? 0.0;
        if ((sVal - tVal).abs() < 1e-4) return;

        final anims = transitionAnimations.putIfAbsent(key, () => {});
        final list = anims.putIfAbsent(fieldName, () => []);

        list.add(
          ScheduledPropAnimation(
            startVal: sVal,
            targetVal: tVal,
            startTimeMs: 0,
            endTimeMs: transitionDurationMs,
            transition: Transition(
              duration: Duration(milliseconds: transitionDurationMs),
              easing: Easing.cubicOut,
            ),
          ),
        );
      }

      addField(currentProps.x, targetProps.x, 'x');
      addField(currentProps.y, targetProps.y, 'y');
      addField(currentProps.z, targetProps.z, 'z');
      addField(currentProps.scale, targetProps.scale, 'scale');
      addField(currentProps.scaleX, targetProps.scaleX, 'scaleX');
      addField(currentProps.scaleY, targetProps.scaleY, 'scaleY');
      addField(currentProps.rotate, targetProps.rotate, 'rotate');
      addField(currentProps.rotateX, targetProps.rotateX, 'rotateX');
      addField(currentProps.rotateY, targetProps.rotateY, 'rotateY');
      addField(currentProps.rotateZ, targetProps.rotateZ, 'rotateZ');
      addField(currentProps.opacity, targetProps.opacity, 'opacity');
      addField(currentProps.width, targetProps.width, 'width');
      addField(currentProps.height, targetProps.height, 'height');
    }

    final transitionSpec = TimelineSpec<K>(
      keyAnimations: transitionAnimations,
      durationMs: transitionDurationMs,
    );

    _activeSpec = transitionSpec;
    _playheadMs = 0;
    _queuedSpec = targetSpec;
  }
}

class Timeline extends Component {
  final void Function(TimelineSequence<Key>) sequence;
  final Component child;
  final bool isolated;
  final bool loop;

  const Timeline({
    Key? key,
    required this.sequence,
    required this.child,
    this.isolated = true,
    this.loop = false,
  }) : super(key: key);

  @override
  get props => (sequence, child, isolated, loop);

  @override
  Iterable<Component>? render() {
    final registry = useMemo(() => TimelineRegistry(), []);
    final (registryKeys, setRegistryKeys) = useState<List<Key>>([]);

    useResource((dispose) {
      void listener() {
        setRegistryKeys(registry.keys.toList());
      }

      registry.addListener(listener);
      dispose(() => registry.removeListener(listener));
      return null;
    }, [registry]);

    // Create the TimelinePlayer instance and cache it.
    final player = useMemo(() => TimelinePlayer<Key>(), []);
    final lastElapsedRef = useRef(0);

    // Recompile the schedule when the sequence or registered keys change.
    final schedule = useMemo(() {
      final seq = TimelineSequence<Key>();
      sequence(seq);
      return compileTimelineSpec<Key>(seq, registryKeys);
    }, [sequence, registryKeys]);

    // Update the player spec when it compiles.
    useEffect(() {
      player.play(schedule);
      lastElapsedRef.value = 0;
      return null;
    }, [schedule]);

    final (playheadMs, setPlayheadMs) = useState(0);

    useFrame((elapsed) {
      final currentMs = elapsed.inMilliseconds;
      var deltaMs = currentMs - lastElapsedRef.value;
      if (deltaMs < 0) {
        deltaMs = currentMs;
      }
      lastElapsedRef.value = currentMs;

      player.tick(Duration(milliseconds: deltaMs), loop: loop);
      setPlayheadMs(player.playheadMs);
    }, active: isolated);

    return [
      ContextProvider<TimelineRegistry?>(
        context: timelineRegistryContext,
        value: registry,
        child: ContextProvider<Map<Key, MotionProps>>(
          context: timelineProgressContext,
          value: player.currentValues,
          child: child,
        ),
      ),
    ];
  }
}
