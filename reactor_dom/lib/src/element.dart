import 'dart:js_interop';
import 'package:web/web.dart' as web;
import 'package:reactor_core/reactor_core.dart';

import 'context.dart';

// A single primitive to manage any HTML Element
class DomElement extends Component {
  final String tag;
  final String? className;
  final String? text;
  final Map<String, String>? style;
  final void Function(web.Event)? onClick;
  final Component? child;

  const DomElement({
    required this.tag,
    this.className,
    this.text,
    this.style,
    this.onClick,
    this.child,
  });

  @override
  Iterable<Component>? render() {
    // Grab the parent reference
    final parent = useContext(domParentContext);

    // Create the element once per component lifecycle
    // Using useResource to create it synchronously without side-effects in render.
    final web.Element element = useResource<web.Element>((onDispose) {
      final el = web.document.createElement(tag);
      return el;
    }, [tag]);

    // Side-Effect: Attach to parent in the commit phase
    useEffect(() {
      if (parent != null) {
        parent.appendChild(element);
        return () => element.remove();
      }
      return null;
    }, [parent, element]);

    // Sync DOM Properties
    useEffect(() {
      if (className != null) {
        element.className = className!;
      } else {
        element.removeAttribute('class');
      }
      return null;
    }, [className, element]);

    useEffect(() {
      if (text != null) element.textContent = text;
      return null;
    }, [text, element]);

    // Sync CSS Styles
    useEffect(() {
      if (element.isA<web.HTMLElement>()) {
        final htmlElement = element as web.HTMLElement;
        if (style != null) {
          // Clear existing styles and apply new ones
          htmlElement.removeAttribute('style');
          style!.forEach((key, value) {
            htmlElement.style.setProperty(key, value);
          });
        } else {
          htmlElement.removeAttribute('style');
        }
      }
      return null;
    }, [style, element]);

    // Manage Event Listeners
    useEffect(() {
      if (onClick != null) {
        final listener = onClick!.toJS;
        element.addEventListener('click', listener);
        return () => element.removeEventListener('click', listener);
      }
      return null;
    }, [onClick, element]);

    if (child == null) return null;

    // Provide THIS element as the new parent for any children!
    return ContextProvider(
      context: domParentContext,
      value: element,
      children: child!,
    );
  }
}
