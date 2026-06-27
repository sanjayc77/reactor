import 'dart:ui' as ui;
import 'package:flutter_wgpu/flutter_wgpu.dart';
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_wgpu/reactor_wgpu.dart';

import 'main.dart' show GpuHUD;

/// Native (dart:io) surface controller.
///
/// Drives the GPU rendering tree (GpuSurface and children) in the same
/// Reconciler loop as the CPU canvas.
class PlatformGpuSurfaceController extends Component {
  final View view;
  final int width;
  final int height;
  final Component child;
  final Portal portal;

  const PlatformGpuSurfaceController({
    super.key,
    required this.view,
    required this.width,
    required this.height,
    required this.child,
    required this.portal,
  });

  @override
  Record? get props => (view, width, height, child, portal);

  @override
  Iterable<Component>? render() {
    final device = useGpuDevice();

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
    if (controller.width != width || controller.height != height) {
      controller.resize(width, height);
    }

    return [
      Stack(
        children: [
          GpuCanvas(
            portal: portal,
            source: TextureSource(
              textureId: controller.textureId ?? 0,
              frameIndex: 0,
            ),
            child: _GpuSurfaceWrapper(
              portal: portal,
              device: device,
              controller: controller,
              view: view,
              width: width,
              height: height,
              child: child,
            ),
          ),
          const GpuHUD(),
        ],
      ),
    ];
  }
}

/// Helper component that reads the portal context, instantiates the GpuSurfaceTarget,
/// and nests the GpuSurface in the main reconciler tree.
class _GpuSurfaceWrapper extends Component {
  final Portal portal;
  final GpuDevice device;
  final WgpuTextureController controller;
  final View view;
  final int width;
  final int height;
  final Component child;

  const _GpuSurfaceWrapper({
    required this.portal,
    required this.device,
    required this.controller,
    required this.view,
    required this.width,
    required this.height,
    required this.child,
  });

  @override
  get props => (portal, device, controller, view, width, height, child);

  @override
  Iterable<Component>? render() {
    final quoteState = useContext(portal);
    final frameIndexRef = useRef<int>(0);

    // Create a stable target that updates only when controller or portal state shifts.
    final target = useMemo(() {
      return TextureSurfaceTarget(
        getTextureView: () => controller.surface!.textureView,
        present: () {
          controller.surface!.present();
          controller.markFrameAvailableSync();

          // Immediately notify the GpuCanvas in the same frame tick.
          frameIndexRef.value++;
          quoteState.trigger(
            TextureSource(
              textureId: controller.textureId ?? 0,
              frameIndex: frameIndexRef.value,
            ),
          );
        },
      );
    }, [controller, quoteState]);

    return [
      ContextProvider<GpuDevice?>(
        context: gpuDeviceContext,
        value: device,
        child: GpuSurface(
          width: width,
          height: height,
          pixelRatio: view.devicePixelRatio,
          format: controller.surface!.format,
          target: target,
          child: child,
        ),
      ),
    ];
  }
}
