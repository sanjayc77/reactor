import 'dart:math' as math;
import 'package:reactor_core/reactor_core.dart' hide Key;
import 'key.dart';
import 'motion.dart';
import '../system/animation/easing.dart';
import '../system/animation/driver.dart';
import '../system/animation/spring.dart';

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

class TimelineStep {
  final Key key;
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

class TimelineSequence {
  final List<dynamic> steps = [];

  TimelineSequence add(
    Key key, {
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
      TimelineStep(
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

  TimelineSequence stagger(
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

class _ScheduledPropAnimation {
  final double? startVal;
  final double targetVal;
  final int startTimeMs;
  final int endTimeMs;
  final Transition transition;

  const _ScheduledPropAnimation({
    required this.startVal,
    required this.targetVal,
    required this.startTimeMs,
    required this.endTimeMs,
    required this.transition,
  });

  double solve(double currentVal, int timeMs) {
    if (timeMs <= startTimeMs) return startVal ?? currentVal;
    if (timeMs >= endTimeMs) return targetVal;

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

class _CompiledSchedule {
  final Map<Key, Map<String, List<_ScheduledPropAnimation>>> keyAnimations = {};
  int durationMs = 0;
}

_CompiledSchedule _compileSchedule(
  TimelineSequence sequence,
  List<Key> gatheredKeys,
) {
  final schedule = _CompiledSchedule();
  int previousStepEndMs = 0;

  for (final step in sequence.steps) {
    if (step is TimelineStep) {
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
        schedule,
        targetKey,
        step.target,
        step.transition,
        startTimeMs,
        endTimeMs,
      );
      previousStepEndMs = math.max(previousStepEndMs, endTimeMs);
    } else if (step is TimelineStaggerStep) {
      final matchedKeys = gatheredKeys.where((k) {
        final val = k is ValueKey ? k.value.toString() : k.toString();
        return val.startsWith(step.prefix);
      }).toList();

      matchedKeys.sort((a, b) {
        final aVal = a is ValueKey ? a.value.toString() : a.toString();
        final bVal = b is ValueKey ? b.value.toString() : b.toString();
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
          schedule,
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

  schedule.durationMs = previousStepEndMs;
  return schedule;
}

void _addAnimForProps(
  _CompiledSchedule schedule,
  Key key,
  MotionProps props,
  Transition transition,
  int startMs,
  int endMs,
) {
  final propAnims = schedule.keyAnimations.putIfAbsent(key, () => {});

  void addField(double? val, String fieldName) {
    if (val == null) return;
    final anims = propAnims.putIfAbsent(fieldName, () => []);

    double? startVal;
    if (anims.isNotEmpty) {
      startVal = anims.last.targetVal;
    }

    anims.add(
      _ScheduledPropAnimation(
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
}

Map<Key, MotionProps> _evaluateSchedule(
  _CompiledSchedule schedule,
  int playheadMs,
) {
  final result = <Key, MotionProps>{};

  for (final entry in schedule.keyAnimations.entries) {
    final key = entry.key;
    final propAnims = entry.value;

    double? x, y, z, scale, scaleX, scaleY;
    double? rotate, rotateX, rotateY, rotateZ, opacity, width, height;

    double? solveField(String fieldName) {
      final anims = propAnims[fieldName];
      if (anims == null || anims.isEmpty) return null;

      _ScheduledPropAnimation? activeAnim;
      for (final anim in anims) {
        if (playheadMs >= anim.startTimeMs) {
          activeAnim = anim;
        }
      }

      if (activeAnim == null) {
        return anims.first.startVal ?? 0.0;
      }

      return activeAnim.solve(activeAnim.startVal ?? 0.0, playheadMs);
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
    );
  }

  return result;
}

class Timeline extends Component {
  final void Function(TimelineSequence) sequence;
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

    final schedule = useMemo(() {
      final seq = TimelineSequence();
      sequence(seq);
      return _compileSchedule(seq, registryKeys);
    }, [sequence, registryKeys]);

    final (playheadMs, setPlayheadMs) = useState(0);

    useFrame((elapsed) {
      int ms = elapsed.inMilliseconds;
      if (loop && schedule.durationMs > 0) {
        ms = (ms % schedule.durationMs).toInt();
      }
      setPlayheadMs(ms);
    }, active: isolated);

    final activeProps = useMemo(() {
      return _evaluateSchedule(schedule, playheadMs);
    }, [schedule, playheadMs]);

    return [
      ContextProvider<TimelineRegistry?>(
        context: timelineRegistryContext,
        value: registry,
        child: ContextProvider<Map<Key, MotionProps>>(
          context: timelineProgressContext,
          value: activeProps,
          child: child,
        ),
      ),
    ];
  }
}
