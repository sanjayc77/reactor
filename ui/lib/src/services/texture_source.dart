/// Identifies a platform-registered GPU texture by its engine `textureId`,
/// for composition as a `View` background via `SceneBuilder.addTexture`.
///
/// Native-only (reactor_ui / `dart:ui` platforms). Web composites via the
/// browser DOM compositor and does not use this interface. The bridge
/// implementation (e.g. `WgpuTextureSource` adapting a
/// `WgpuTextureController`) lives outside reactor_ui, in the app or an adapter
/// package — reactor_ui stays GPU-backend-agnostic.
class TextureSource {
  /// The platform texture identifier registered with the engine.
  final int textureId;

  /// The frame index of the texture.
  final int frameIndex;

  /// Create a new [TextureSource].
  const TextureSource({required this.textureId, required this.frameIndex});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TextureSource &&
          textureId == other.textureId &&
          frameIndex == other.frameIndex;

  @override
  int get hashCode => Object.hash(textureId, frameIndex);
}
