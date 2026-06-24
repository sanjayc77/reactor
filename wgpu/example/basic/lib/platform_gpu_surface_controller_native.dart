import 'dart:ui' as ui;
import 'package:flutter_wgpu/flutter_wgpu.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_wgpu/reactor_wgpu.dart';

import 'gpu_canvas.dart';
import 'main.dart' show GpuHUD;

/// Adapts a [WgpuTextureController] to reactor_ui's native [TextureSource]
/// interface so its off-screen GPU texture is composited as a zero-copy
/// scene-level `addTexture` background layer via [GpuCanvas].
///
/// Interim home: its canonical home is the planned `reactor_ui_wgpu` package,
/// where `WgpuTextureSource` will be the seam between reactor_ui (GPU-agnostic)
/// and the flutter_wgpu backend.
// class WgpuTextureSource implements TextureSource {
//   final WgpuTextureController controller;

//   const WgpuTextureSource(this.controller, this.frameIndex);

//   @override
//   int get textureId => controller.textureId ?? 0;

//   @override
//   final int frameIndex;
// }

/// Native (dart:io) surface controller.
///
/// Asynchronously initializes a [WgpuTextureController] (an off-screen GPU
/// texture registered with the engine), then renders a [Stack] with a
/// [GpuCanvas] (hosting the GPU render loop, composited as the zero-copy
/// background) and a [GpuHUD] overlay on top.
class PlatformGpuSurfaceController extends Component {
  final View view;
  final int width;
  final int height;

  const PlatformGpuSurfaceController({
    super.key,
    required this.view,
    required this.width,
    required this.height,
  });

  @override
  Record? get props => (view, width, height);

  @override
  Iterable<Component>? render() {
    final device = useGPUDevice();

    // Asynchronously initialize WgpuTextureController using the device handle.
    final asyncController = useAsync(
      () async {
        final controller = WgpuTextureController(
          deviceHandle: (device as WgpuDevice).handle,
          width: width,
          height: height,
        );
        await controller.initialize();
        return controller;
      },
      [device],
      'PlatformGpuSurfaceController:controller',
    );

    return switch (asyncController) {
      AsyncLoading() => [
        Center(
          child: Text(
            'Initializing Texture Controller...',
            style: TextStyle(color: ui.Color(0xFF8A8F98)),
          ),
        ),
      ],
      AsyncError(:final error) => [
        Center(
          child: Text(
            'Error initializing GPU: $error',
            style: const TextStyle(color: ui.Color(0xFFFF5252)),
          ),
        ),
      ],
      AsyncData(:final data) => _buildSurface(device, data),
    };
  }

  Iterable<Component> _buildSurface(
    GpuDevice device,
    WgpuTextureController controller,
  ) {
    // Dynamically resize the controller if the physical surface size changes.
    useEffect(() {
      if (controller.width != width || controller.height != height) {
        controller.resize(width, height);
      }
      return null;
    }, [controller, width, height]);

    final (frameIndex, incrementFrameIndex) = useCounter(0, 'frameIndex');
    final (textureId, setTextureId) = useState(
      controller.textureId ?? 0,
      'textureId',
    );

    final target = useMemo(() {
      return TextureSurfaceTarget(
        getTextureView: () => controller.surface!.textureView,
        present: () {
          controller.surface!.present();
          controller.markFrameAvailableSync();

          setTextureId(controller.textureId ?? 0);
          incrementFrameIndex();
          // view.composite();
        },
      );
    }, [controller, view]);

    return [
      Stack(
        children: [
          GpuCanvas(
            source: TextureSource(textureId: textureId, frameIndex: frameIndex),
            child: GpuSurface(
              width: width,
              height: height,
              pixelRatio: view.devicePixelRatio,
              format: controller.surface!.format,
              target: target,
              child: const GpuRender(
                child: GPUClear(color: GpuColor(0.05, 0.15, 0.3, 1.0)),
              ),
            ),
          ),
          const GpuHUD(),
        ],
      ),
    ];
  }
}
