import 'package:reactor_core/reactor_core.dart';

class TestComponent extends Component {
  final Iterable<Component>? Function(dynamic data) renderFn;
  final dynamic data;

  const TestComponent(this.renderFn, [this.data, Key? key]) : super(key: key);

  @override
  Iterable<Component>? render() {
    return renderFn(data);
  }
}
