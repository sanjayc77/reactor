import 'package:meta/meta.dart';
import 'package:reactor_core/reactor_core.dart' hide Key;
import 'key.dart';
import 'style.dart';
import 'stylesheet.dart';
import '../builtins.dart';

@immutable
abstract class Widget extends Component {
  final Style? styles;

  const Widget({Key? key, this.styles}) : super(key: key);

  @override
  @nonVirtual
  Iterable<Component>? render() {
    Component? result = build();
    if (result == null) return null;

    if (styles != null) {
      result = Styled(style: styles!, child: result);
    }
    return result;
  }

  /// Describes the part of the user interface represented by this widget.
  @protected
  Component? build();
}

/// The context used to pass [BoxConstraints] down the component tree.
final constraintsContext = createContext<BoxConstraints>(
  const BoxConstraints(),
  'ConstraintsContext',
);

/// An immutable widget that does not maintain its own internal mutable state
/// object.
///
/// A [StatelessWidget] is a component that you describe entirely by its
/// configuration (its properties) and uses the [build] method to describe the
/// part of the UI it represents.
///
/// Because the core component boundaries are stateless and immutable, any state
/// or side-effects should be cleanly decoupled into the hooks system if needed.
/// The hook mechanism (like [useState], [useEffect]) tracks state per-component
/// fiber globally during the render execution, meaning hooks work seamlessly
/// inside a [StatelessWidget].
///
/// Example:
/// ```dart
/// class GreetingWidget extends StatelessWidget {
///   final String name;
///
///   const GreetingWidget({required this.name});
///
///   @override
///   Component? build() {
///     return Text('Hello, $name!');
///   }
/// }
/// ```
abstract class StatelessWidget extends Widget {
  const StatelessWidget({super.key, super.styles});

  @override
  Component? build();
}

/// An immutable widget definition that maintains state across renders.
///
/// A [StatefulWidget] acts as a standard immutable [Component] where its render
/// manager uses hooks to allocate, retain, and call methods on a mutable
/// [State] object. This allows orchestrating a classical class-based lifecycle
/// on top of a hooks-based architecture.
///
/// This widget coordinates with a separate [State] object created via
/// [createState].
///
/// Example:
/// ```dart
/// class CounterWidget extends StatefulWidget {
///   final int step;
///
///   const CounterWidget({this.step = 1});
///
///   @override
///   State<CounterWidget> createState() => _CounterWidgetState();
/// }
///
/// class _CounterWidgetState extends State<CounterWidget> {
///   int _count = 0;
///
///   @override
///   void initState() {
///     super.initState();
///     print('Counter widget created!');
///   }
///
///   @override
///   Component? build() {
///     return Button(
///       label: 'Count: $_count',
///       onPressed: () {
///         setState(() {
///           _count += widget.step;
///         });
///       },
///     );
///   }
/// }
/// ```
abstract class StatefulWidget extends Widget {
  const StatefulWidget({super.key, super.styles});

  // Factory method to create the mutable state
  State createState();

  @override
  Component? build() {
    // 1. Get a trigger to force re-renders when setState is called
    final (rebuildCount, setRebuildCount) = useState(0);

    // 2. Persist the State object across renders
    final stateRef = useRef<State?>(null);

    // 3. Initialize on first render
    if (stateRef.value == null) {
      final state = createState();

      // Inject the framework bindings into the state object
      state._widget = this;

      // Fire the creation lifecycle
      state.initState();
      stateRef.value = state;
    } else {
      // 4. Handle widget updates without losing state
      final oldWidget = stateRef.value!._widget;

      if (!identical(oldWidget, this)) {
        stateRef.value!._widget = this;
        stateRef.value!.didUpdateWidget(oldWidget);
      }
    }

    final state = stateRef.value!;
    state._setStateFn = () => setRebuildCount(rebuildCount + 1);

    // 5. Handle unmounting cleanup
    useEffect(() {
      return () {
        state.dispose();
      };
    }, const []);

    // 6. Delegate the actual rendering to the user's State object
    return state.build();
  }
}

/// The mutable state object
abstract class State<T extends StatefulWidget> {
  late T _widget;
  T get widget => _widget;

  late void Function() _setStateFn;

  @protected
  @mustCallSuper
  void initState() {}

  @protected
  @mustCallSuper
  void didUpdateWidget(covariant T oldWidget) {}

  @protected
  @mustCallSuper
  void dispose() {}

  @protected
  void setState(void Function() fn) {
    // 1. Run the user's state mutation
    fn();
    // 2. Trigger the hook manager to re-render the StatefulWidget Component
    _setStateFn();
  }

  // The actual build method returning the UI subtree
  @protected
  Component? build();
}
