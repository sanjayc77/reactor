import 'package:web/web.dart' as web;
import 'package:reactor_core/reactor_core.dart';

import 'element.dart';

// Flutter-styled Composable Widgets
class Div extends Component {
  final String? className;
  final Map<String, String>? style;
  final Component child;
  const Div({this.className, this.style, required this.child});

  @override
  Iterable<Component>? render() => [
    DomElement(tag: 'div', className: className, style: style, child: child),
  ];
}

class Button extends Component {
  final String label;
  final Map<String, String>? style;
  final void Function(web.Event)? onClick;
  const Button({required this.label, this.style, this.onClick});

  @override
  Iterable<Component>? render() => [
    DomElement(tag: 'button', text: label, style: style, onClick: onClick),
  ];
}
