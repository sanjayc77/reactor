# Reactor DOM

This document outlines how `reactor`, a platform-agnostic UI library, can be used to program the Browser's DOM via a theoretical `reactor-dom` library.

Because the reconciler abstracts away the host environment entirely, all DOM manipulation can be performed using hooks and context.

## Proposed Plan: Context-Based DOM Rendering
Instead of building a complex adapter interface to diff the tree, we can use `reactor`'s logical `Fiber` tree to drive effects that mutate the `dart:html` DOM.

1. **Context for Hierarchy:** We introduce a `domParentContext` that holds the current parent `dart:html.Element`. Each DOM component reads this context to know where to append its own element, and then updates the context for its children.
2. **Hook-driven lifecycle:** We use `useResource` to create the HTML elements and `useEffect` to attach them to the actual DOM and clean them up when the component unmounts.
3. **Property Syncing:** We use `useEffect` to synchronize the immutable Dart properties (like `className` and `onClick`) with the mutable HTML DOM properties.

## Evaluation of Hooks

### 1. Implemented Hooks (Sufficient for DOM)
The current hooks in `reactor` are highly capable and cover the vast majority of DOM binding needs:
* **`useResource`**: Crucial for creating the `html.Element` synchronously so it can be passed down the Context to children during the same render pass.
* **`useContext`**: Essential for implicitly passing the parent `html.Element` down the component tree so children know where to append themselves.
* **`useEffect`**: Required to synchronize immutable properties into mutable DOM properties. It handles appending the element to its parent, as well as managing event listeners (e.g., `button.onClick.listen(...)`) by providing the `.cancel()` function directly as the cleanup return.
* **`useRef`**: Excellent for capturing the underlying `html.Element` so parent components can imperatively invoke operations (like `.focus()`).

### 2. Hooks that might need to be implemented
To achieve a fully robust DOM integration, consider these additions:
* **`useLayoutEffect` (in `reactor`)**: Currently, `useEffect` running during the commit phase acts synchronously, which functions correctly for DOM manipulations avoiding a layout flicker. However, if `useEffect` is made asynchronous in the future for performance, a synchronous `useLayoutEffect` will be necessary specifically to block DOM paints.
* **`useHostEventListener` (in `reactor-dom`)**: A custom hook combining `useLatestRef` and `useEffect` specifically dedicated to efficiently binding and updating event delegates without having to tear down and recreate the `dart:html.EventStream` subscription on every callback change.

## Code Snippets

### 1. The Core Infrastructure (`reactor-dom.dart`)
We build a universal `DomElement` widget acting as the base primitive, and compose Flutter-styled named widgets over it.

```dart
import 'dart:html' as html;
import 'package:reactor_core/reactor_core.dart';

// 1. Context to pass the closest parent element down the tree
final domParentContext = createContext<html.Element?>(null);

// 2. A single primitive to manage any HTML Element
class DomElement extends Component {
  final String tag;
  final String? className;
  final String? text;
  final void Function(html.Event)? onClick;
  final Component? child;

  const DomElement({
    required this.tag,
    this.className,
    this.text,
    this.onClick,
    this.child,
  });

  @override
  Iterable<Component>? render() {
    // Grab the parent reference
    final parent = useContext(domParentContext);

    // Create the element once per component lifecycle
    // Using useResource to create it synchronously without side-effects in render. 
    // We defer appending it to the parent to a useEffect to keep render pure.
    final element = useResource((onDispose) {
      final el = html.document.createElement(tag);
      return el;
    }, [tag]);

    // Side-Effect: Attach to parent in the commit phase
    useEffect(() {
      if (parent != null) {
        parent.append(element);
        return element.remove;
      }
      return null; // Return null if nothing to clean up
    }, [parent, element]);

    // Sync DOM Properties
    useEffect(() {
      if (className != null) {
        element.className = className!;
      } else {
        element.removeAttribute('class');
      }
    }, [className, element]);

    useEffect(() {
      if (text != null) element.text = text;
    }, [text, element]);

    // Manage Event Listeners
    useEffect(() {
      if (onClick != null) {
        final sub = element.onClick.listen(onClick);
        return sub.cancel;
      }
      return null;
    }, [onClick, element]);

    if (child == null) return null;

    // Provide THIS element as the new parent for any children!
    // This updates the domParentContext for all descendants.
    return [
      ContextProvider(
        context: domParentContext,
        value: element,
        child: child!,
      )
    ];
  }
}
```

### 2. Composing the API (`main.dart`)
This translates to an extremely clean, Flutter-like development experience using the `Widget` class.

```dart
import 'dart:html' as html;
import 'package:reactor_core/reactor_core.dart';
import 'package:reactor_dom/reactor_dom.dart'; // From above

// 3. Flutter-styled Composable Widgets
class Div extends Component {
  final String? className;
  final Component child;
  const Div({this.className, required this.child});

  @override
  Iterable<Component>? render() => [DomElement(tag: 'div', className: className, child: child)];
}

class Button extends Component {
  final String label;
  final void Function(html.Event)? onClick;
  const Button({required this.label, this.onClick});

  @override
  Iterable<Component>? render() => [DomElement(tag: 'button', text: label, onClick: onClick)];
}

// The User Application Layer
class CounterApp extends Widget<({int count, void Function(int) setCount})> {
  const CounterApp();

  @override
  createState() {
    final (count, setCount) = useState(0);
    return (count: count, setCount: setCount);
  }

  @override
  Component build(state) {
    return Div(
      className: 'app-container flex-col',
      child: Button(
        label: 'Clicked ${state.count} times',
        onClick: (_) => state.setCount(state.count + 1),
      ),
    );
  }
}

// Bootstrapping the DOM rendering engine
void renderDom(Component app, html.Element container) {
  reconcile(
    ContextProvider(
      context: domParentContext,
      value: container, // The root container from actual HTML
      child: app,
    )
  );
}

void main() {
  final container = html.document.getElementById('root')!;
  renderDom(const CounterApp(), container);
}
```
