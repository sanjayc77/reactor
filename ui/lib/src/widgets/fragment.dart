import 'package:reactor_ui/reactor_ui.dart';

class Fragment extends Component {
  final List<Component> children;
  const Fragment(this.children);

  @override
  get props => (children,);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Fragment) return false;
    return listEquals(children, other.children);
  }

  @override
  int get hashCode => Object.hashAll(children);

  @override
  Map<String, dynamic> toDebugJSON() => {
        ...super.toDebugJSON(),
        'childrenCount': children.length,
      };

  @override
  Iterable<Component> render() => children;
}
