import 'package:reactor/reactor.dart';

class TestComponent extends Component {
  final Iterable<Component>? Function(dynamic props) renderFn;
  final dynamic props;

  const TestComponent(this.renderFn, [this.props]);

  @override
  Iterable<Component>? render() {
    return renderFn(props);
  }
}
