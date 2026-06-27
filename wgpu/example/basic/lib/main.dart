import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/widgets.dart' show WidgetsFlutterBinding;
import 'package:gpux/gpux.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_wgpu/reactor_wgpu.dart';

import 'platform_gpu_surface_controller_native.dart';

/// Root app (native): requests a GPU device, then mounts the platform-specific
/// surface controller. Native-only entrypoint — the web entrypoint is
/// `main_web.dart` (reactor_dom + DOM canvas).
/// Global portal for cross-reconciler GPU coordination.
final gpuPortal = Portal('gpuPortal');

class App extends Component {
  const App({super.key});

  @override
  get props => const ();

  @override
  Iterable<Component>? render() {
    final view = useContext(viewContext);
    if (view == null) return null;

    // Subscribe to constraints changes so the App re-renders on window resize.
    final constraints = useContext(constraintsContext);
    final width = (constraints.maxWidth * view.devicePixelRatio).round();
    final height = (constraints.maxHeight * view.devicePixelRatio).round();

    return GpuDeviceProvider(
      child: PlatformGpuSurfaceController(
        view: view,
        width: width,
        height: height,
        portal: gpuPortal,
        child: const GpuRender(
          child: AnimatedClear(color: GpuColor(0.05, 0.15, 0.3, 1.0)),
        ),
      ),
      loading: const Center(
        child: Text(
          'Requesting GPU Device...',
          style: TextStyle(color: ui.Color(0xFF8A8F98)),
        ),
      ),
      errorBuilder: (error) {
        return Center(
          child: Text(
            'Error: $error',
            style: const TextStyle(color: ui.Color(0xFFFF5252)),
          ),
        );
      },
    );
  }
}

class AnimatedClear extends Component {
  final GpuColor color;

  const AnimatedClear({super.key, required this.color});

  @override
  get props => (color,);

  @override
  Iterable<Component>? render() {
    final tRef = useRef<double>(0.0);

    useFrame((elapsed) {
      final seconds = elapsed.inMicroseconds / 1e6;
      final val = ((math.sin(seconds * 2.0) + 1.0) / 2.0) * 1.15;
      tRef.value = val;
    });

    final t = tRef.value;
    final animatedColor = GpuColor(
      color.r + (1.0 - color.r) * t,
      color.g + (1.0 - color.g) * t,
      color.b + (1.0 - color.b) * t,
      color.a,
    );

    return [GpuClear(color: animatedColor)];
  }
}

/// HUD overlay shown above the GPU content (reactor_ui).
class GpuHUD extends StatelessWidget {
  const GpuHUD({super.key});

  @override
  get props => const ();

  @override
  Component? build() {
    return Theme(
      data: ThemeData.dark(),
      child: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Reactor GPU',
              style: TextStyle(
                fontSize: 32,
                fontWeight: ui.FontWeight.bold,
                color: ui.Color(0xFFE1E1E6),
              ),
            ),
            SizedBox(height: 12),
            Text(
              'Zero-copy GPU Composition',
              style: TextStyle(fontSize: 16, color: ui.Color(0xFF8A8F98)),
            ),
          ],
        ),
      ),
    );
  }
}

void main() {
  // Ensure Flutter bindings (including ServicesBinding for platform channels)
  // are initialized.
  WidgetsFlutterBinding.ensureInitialized();

  // Start the reactor_ui renderer (dart:ui). Native-only.
  render(const App());
}
