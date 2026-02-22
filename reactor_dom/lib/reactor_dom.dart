import 'package:web/web.dart' as web;
import 'package:reactor_core/reactor_core.dart';

export 'src/context.dart';
export 'src/element.dart';
export 'src/widgets.dart';

import 'src/context.dart';

/// Bootstraps the DOM rendering engine.
void renderDom(Component app, web.Element container) {
  render(
    ContextProvider(
      context: domParentContext,
      value: container, // The root container from actual HTML
      child: app,
    ),
  );
}
