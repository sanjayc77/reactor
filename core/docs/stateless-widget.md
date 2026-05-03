# StatelessWidget Abstraction

While `StatefulWidget` orchestrates a complex dance of hooks to maintain a mutable state object, a `StatelessWidget` in this architecture is incredibly simple. In fact, it can be viewed merely as an alias for a basic `Component` that uses the familiar Flutter `build()` method name instead of `render()`.

Because the core `Component` class is already designed to be strictly immutable and relies on hooks or pure rendering, it semantically works exactly like a `StatelessWidget`.

## The Architecture Map

1. **The `StatelessWidget`**: An abstract class extending `Component`.
2. **The `build` method**: A new abstract method that subclasses implement instead of `render()`.
3. **The Translation**: The base `render()` method is simply overridden to extract the `layoutContext` and call `build(context)`.

## Example Implementation

Here is how you would implement it in `reactor_core`, ignoring any pre-existing widgets:

```dart
import 'package:meta/meta.dart';
import 'package:reactor_core/reactor_core.dart';

/// An immutable widget that does not maintain its own internal mutable state object.
abstract class StatelessWidget extends Component {
  const StatelessWidget({super.key, super.id});

  @override
  @nonVirtual
  Iterable<Component>? render() {
    final context = useContext(layoutContext);
    return build(context);
  }

  /// Describes the part of the user interface represented by this widget.
  @protected
  Iterable<Component>? build(BoxConstraints context);
}
```

## Usage

Using `StatelessWidget` provides a familiar API for developers coming from Flutter, where they override `build` instead of `render`:

```dart
class GreetingWidget extends StatelessWidget {
  final String name;

  const GreetingWidget({required this.name, super.key});

  @override
  Iterable<Component>? build(BoxConstraints context) {
    return [
      Text('Hello, $name!'),
    ];
  }
}
```

## Hooks in StatelessWidget?

Interestingly, because the underlying hook mechanism (`useState`, `useEffect`, etc.) tracks state per-component fiber globally during the `render()` execution, **hooks will actually work perfectly inside a `StatelessWidget`**. 

This represents how `HookWidget` from the `flutter_hooks` package operates in Flutter. A `StatelessWidget` here is, practically speaking, already a `HookWidget`!

```dart
class HookCounterWidget extends StatelessWidget {
  const HookCounterWidget({super.key});

  @override
  Iterable<Component>? build(BoxConstraints context) {
    // 🤯 Hooks work seamlessly inside a pure StatelessWidget!
    final (count, setCount) = useState(0);

    return [
      Button(
        label: 'Count: $count',
        onPressed: () => setCount(count + 1),
      ),
    ];
  }
}
```

## Conclusion

This simplicity highlights the power of the core `Component` philosophy: the component boundaries are always stateless and immutable, and any state or side-effects are cleanly decoupled into the hooks system. Adding a `StatelessWidget` class is primarily a stylistic choice to help bridge the mental model for Flutter developers.
