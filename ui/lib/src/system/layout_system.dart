import 'package:reactor_ui/reactor_ui.dart';
import '../services/view.dart';

/// The core layout and painting system for Reactor UI.
///
/// This component encapsulates the top-level layout reduction pass and
/// hands off the resulting [Layout] tree to the [View] to be painted.
class LayoutSystem extends Component {
  final Component child;
  final View view;

  const LayoutSystem({
    required this.child,
    required this.view,
  });

  @override
  get props => (child, view);

  @override
  Map<String, dynamic> toDebugJSON() => {
        ...super.toDebugJSON(),
        'viewId': view.viewId,
      };

  @override
  Iterable<Component>? render() {
    final (constraints, setConstraints) = useState(view.constraints);

    useResource((dispose) {
      void listener() => setConstraints(view.constraints);
      view.addListener(listener);
      dispose(() => view.removeListener(listener));
    }, [view]);

    return [
      Gather<Layout>(
        children: [
          ContextProvider<BoxConstraints>(
            context: constraintsContext,
            value: constraints,
            child: child,
          ),
        ],
        then: (results) {
          assert(
            results.length == 1,
            'LayoutSystem expected 1 result, got ${results.length}',
          );
          if (results.isNotEmpty) {
            view.updateLayout(results.first, Theme.of());
          }
          return null;
        },
      )
    ];
  }
}
