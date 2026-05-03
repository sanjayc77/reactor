# StatefulWidget Abstraction over Hooks

Building a Flutter-like `StatefulWidget` abstraction on top of a hooks-based architecture is a very elegant way to see how powerful hooks are. 

Because the `Component` architecture already supports persisting mutable objects across renders (`useRef`), triggering re-renders (`useState`), and observing mount/unmount lifecycles (`useEffect`), we can compose these primitives together to orchestrate a classical class-based lifecycle.

## The Architecture Map

1. **The `StatefulWidget`**: This is just a standard immutable `Component`. Its `render()` method acts as the "manager" that uses hooks to allocate, retain, and call methods on a mutable `State` object.
2. **The `State`**: A pure Dart class that holds the mutable state, lifecycle callbacks (`initState`, `didUpdateWidget`, `dispose`), and the actual `build()` method.
3. **Persisting the State**: We use `useRef<State?>` to hold onto the state object across renders.
4. **`setState` trigger**: We use a dummy `useState` hook to grab a state-setter function. We pass this tightly bound function to the `State` object so it can trigger the `Component`'s reconciler to re-render.
5. **Lifecycles**:
    - `initState`: Called synchronously right after `createState()` the very first time `render()` runs.
    - `didUpdateWidget`: Called when `oldWidget != newWidget` (component changed) but the `State` instance has been retained.
    - `dispose`: Called via the cleanup function of a `useEffect` with empty dependencies (`[]`) when the component unmounts.

## Example Implementation

Here is how you could easily drop this into `reactor_core`:

```dart
import 'package:meta/meta.dart';
import 'package:reactor_core/reactor_core.dart';

/// The immutable widget definition
abstract class StatefulWidget extends Component {
  const StatefulWidget({super.key, super.id});

  // Factory method to create the mutable state
  State createState();

  @override
  Iterable<Component>? render() {
    // 1. Get a trigger to force re-renders when setState is called
    final (rebuildCount, setRebuildCount) = useState(0);

    // 2. Persist the State object across renders
    final stateRef = useRef<State?>(null);

    // 3. Initialize on first render
    if (stateRef.value == null) {
      final state = createState();
      
      // Inject the framework bindings into the state object
      state._widget = this;
      state._setStateFn = () => setRebuildCount(rebuildCount + 1);
      
      // Fire the creation lifecycle
      state.initState();
      stateRef.value = state;
    } else {
      // 4. Handle widget updates without losing state
      final oldWidget = stateRef.value!._widget;
      
      // Because your framework optimizes by reference equality (identical),
      // we only hit this block if the user passed a new component instance.
      if (!identical(oldWidget, this)) {
         stateRef.value!._widget = this;
         // Fire the update lifecycle 
         stateRef.value!.didUpdateWidget(oldWidget);
      }
    }

    final state = stateRef.value!;

    // Extract the layout context
    final context = useContext(layoutContext);

    // 5. Handle unmounting cleanup
    useEffect(() {
      return () {
        // Fire the teardown lifecycle when the Component unmounts
        state.dispose();
      };
    }, const []); // Empty deps: runs effect on mount, cleanup on unmount

    // 6. Delegate the actual rendering to the user's State object
    return state.build(context);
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
  Iterable<Component>? build(BoxConstraints context);
}
```

## Usage

With that code in place, building a Flutter-like widget works exactly as expected, bridging perfectly into the surrounding hook-based ecosystem:

```dart
class CounterWidget extends StatefulWidget {
  final int step;
  
  const CounterWidget({this.step = 1, super.key});

  @override
  State<CounterWidget> createState() => _CounterWidgetState();
}

class _CounterWidgetState extends State<CounterWidget> {
  int _count = 0;

  @override
  void initState() {
    super.initState();
    print('Counter widget created!');
  }

  @override
  void didUpdateWidget(CounterWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.step != widget.step) {
      print('Step changed from ${oldWidget.step} to ${widget.step}');
    }
  }

  @override
  void dispose() {
    print('Counter widget destroyed!');
    super.dispose();
  }

  @override
  Iterable<Component>? build(BoxConstraints context) {
    return [
      Button(
        label: 'Count: $_count',
        onPressed: () {
          setState(() {
            _count += widget.step;
          });
        },
      ),
    ];
  }
}
```

## Why this works perfectly with the Component Architecture

Because the `StatefulWidget` class extends `Component`, it adheres to strict `const` boundaries and `identical(old, new)` bailout rules. The `Reconciler` doesn't even know it is processing a `StatefulWidget`; to the framework, it just looks like a normal `Component` that uses `useRef`, `useState`, and `useEffect` under the hood.
