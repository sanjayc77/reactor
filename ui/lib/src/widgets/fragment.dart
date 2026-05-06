import 'package:reactor_core/reactor_core.dart';

class Fragment extends Component {
  final List<Component> children;
  const Fragment(this.children);

  @override
  get props => (children,);

  @override
  Iterable<Component> render() => children;
}
