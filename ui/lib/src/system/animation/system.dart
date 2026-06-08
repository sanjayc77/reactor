import 'package:reactor_core/reactor_core.dart';
import '../../services/host.dart';
import 'driver.dart';
import 'registry.dart';

/// A system component that manages and injects the animation execution context.
///
/// It instantiates and provides a [MotionDriver] for frame ticking and a
/// [MotionRegistry] for Shared Element Transitions (SET).
class AnimationSystem extends Component {
  final Component child;
  final Host host;

  const AnimationSystem({
    super.key,
    required this.child,
    required this.host,
  });

  @override
  get props => (child, host);

  @override
  Iterable<Component>? render() {
    final driver = useMemo(() => MotionDriver(host), [host]);
    final registry = useMemo(() => MotionRegistry(), []);

    // Clean up driver when system is unmounted
    useResource((dispose) {
      dispose(() {
        driver.dispose();
      });
      return null;
    }, [driver]);

    return [
      ContextProvider<MotionDriver?>(
        context: motionDriverContext,
        value: driver,
        child: ContextProvider<MotionRegistry?>(
          context: motionRegistryContext,
          value: registry,
          child: child,
        ),
      ),
    ];
  }
}
