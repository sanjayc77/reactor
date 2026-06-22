import 'dart:js_interop';
import 'package:gpux/gpux.dart';
import 'package:reactor_core/reactor_core.dart';
import 'package:reactor_dom/reactor_dom.dart';
import 'package:reactor_wgpu/reactor_wgpu.dart';
import 'package:web/web.dart' as web;

/// Root app (web): requests a GPU device, then mounts the web GPU surface
/// (DOM `<canvas>` + [WebSurfaceTarget]) and a reactor_dom HUD overlay. The
/// browser composites the canvas and the HUD as separate DOM layers —
/// genuinely zero-copy.
class App extends Component {
  const App({super.key});

  @override
  get props => const ();

  @override
  Iterable<Component>? render() => [
    GPUDeviceProvider(child: const WebGpuApp()),
  ];
}

/// Web GPU surface: a raw DOM `<canvas>` (owned by this component, appended to
/// the DOM parent) configured as a [WebSurfaceTarget] for a [GpuSurface], with
/// a reactor_dom HUD overlaid via CSS absolute positioning.
///
/// Unlike native, there is no `GpuCanvas` / `addTexture` composite — the
/// browser's DOM compositor presents the canvas directly. There is also no
/// `useFrame` (reactor_ui's `MotionDriver` is unavailable on web); the GPU
/// frame is rendered once the surface's color view is ready (see
/// [WebGpuFrameRunner]), and the reconciler is driven by `requestAnimationFrame`
/// via the `onNeedUpdate` bootstrap in [main].
class WebGpuApp extends Component {
  const WebGpuApp({super.key});

  @override
  get props => const ();

  @override
  Iterable<Component>? render() {
    final parent = useContext(domParentContext);

    // Create the canvas as a raw DOM element (not a reactor_dom widget) and
    // append it to the DOM parent. WebSurfaceTarget configures its
    // GPUCanvasContext; the browser presents it as a DOM layer.
    final canvas = useMemo<web.HTMLCanvasElement>(
      () => web.document.createElement('canvas') as web.HTMLCanvasElement,
      const [],
      'WebGpuApp:canvas',
    );

    final width = web.window.innerWidth;
    final height = web.window.innerHeight;

    useEffect(
      () {
        canvas.width = width;
        canvas.height = height;
        canvas.style
          ..position = 'absolute'
          ..top = '0px'
          ..left = '0px'
          ..width = '100vw'
          ..height = '100vh'
          ..display = 'block';
        parent?.appendChild(canvas);
        return () => canvas.remove();
      },
      [canvas, parent, width, height],
      'WebGpuApp:mount',
    );

    final target = useMemo(() => WebSurfaceTarget(canvas), [
      canvas,
    ], 'WebGpuApp:target');

    return [
      // Headless GPU surface host: configures the canvas context, provides the
      // SurfaceFrame, renders one frame (static solid clear). Emits no DOM.
      GpuSurface(
        width: width,
        height: height,
        target: target,
        child: const GpuRender(
          child: GPUClear(color: GpuColor(0.05, 0.15, 0.3, 1.0)),
        ),
      ),
      // HUD overlay (reactor_dom) — a DOM sibling of the canvas, composited on
      // top by the browser.
      DomElement(
        tag: 'div',
        style: {
          'position': 'absolute',
          'top': '50%',
          'left': '50%',
          'transform': 'translate(-50%, -50%)',
          'text-align': 'center',
          'color': '#E1E1E6',
          'font-family': 'system-ui, sans-serif',
          'pointer-events': 'none',
        },
        child: DomElement(
          tag: 'div',
          child: DomElement(
            tag: 'div',
            text: 'Reactor GPU',
            style: {'font-size': '32px', 'font-weight': 'bold'},
          ),
        ),
      ),
    ];
  }
}

void main() {
  final body = web.document.body!;
  body.style.margin = '0';

  // rAF-driven reconciler: when the tree is dirty (e.g. the surface's color
  // view becomes available, or future animation state changes), schedule a
  // reconcile on the next browser frame. For a static scene this fires once on
  // mount, then the system is quiescent.
  final app = ContextProvider(
    context: domParentContext,
    value: body,
    child: const App(),
  );
  reconcile(app, (r) {
    web.window.requestAnimationFrame(((double _) => r.reconcile()).toJS);
  });
}
