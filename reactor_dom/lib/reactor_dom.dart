import 'dart:js_interop';
import 'package:web/web.dart' as web;
import 'package:reactor_core/reactor_core.dart';

export 'src/context.dart';
export 'src/element.dart';
export 'src/widgets.dart';

import 'src/context.dart';

/// Bootstraps the DOM rendering engine.
///
/// Waits for the DOM to be ready before mounting the application to the provided [container].
void renderDom(Component app, web.Element container) {
  _onDomReady(() {
    if (!container.isConnected) {
      web.document.body?.appendChild(container);
    }

    render(
      ContextProvider(
        context: domParentContext,
        value: container, // The root container from actual HTML
        children: app,
      ),
    );
  });
}

void _onDomReady(void Function() callback) {
  final readyState = web.document.readyState;
  if (readyState == 'complete' || readyState == 'interactive') {
    callback();
  } else {
    bool fired = false;
    web.document.addEventListener(
      'readystatechange',
      ((web.Event _) {
        if (fired) return;
        final state = web.document.readyState;
        if (state == 'complete' || state == 'interactive') {
          fired = true;
          callback();
        }
      }).toJS,
    );
  }
}
