# Agent Instructions: GPU Programming Support in Reactor (`reactor_wgpu`)

> [!IMPORTANT]
> **LLM SESSION ORIENTATION**: If you are starting a new session, read this file first to understand the context, architecture, progress, and next steps for the `reactor_wgpu` package.

## Goal
The goal of `reactor_wgpu` is to provide declarative, composable Reactor components on top of the cross-platform GPU programming facade `gpux`. This allows developers to build GPU rendering and compute applications reactively, managing GPU state and render loops via Reactor's component model (e.g., hooks, reconciliation).

We will use `use.gpu` library as the foundation for our implementation. It already implements this feature in typescript, albeit only for WebGPU. So should be heavily referenced for inspiration, guidance and best practices, but not directly copied. Focus should be on copying the abstractions and design patterns. The LLM can read the `use.gpu` library implementation by using the `opensrc path gitlab.com/unconed/use.gpu` skill.

For deep architectural orientation and learnings from Steven Wittens' design philosophy (e.g., shader closures, executable trees, reactive render passes), refer to the [Use.GPU Architectural Discussions](file:///Users/sanjay/work/dart-projects/reactor-wgpu/wgpu/discussions/use_gpu.md) (not checked in to git).

This project also serves as a hands-on learning tool for understanding GPU programming abstractions (WebGPU standard mapped to Dart). The author wants to bitwise build the reactor component API along with the LLM starting with the lowest foundational abstraction that the next level depends on. Each iteration should introduce a new abstraction and how it builds on top of the previous one by engaging in a brainstorming session to determine the best way to map the abstraction to Reactor's component model and lifecycle states. Use the `Iterative Development Strategy` to guide the development process.

### DOs and DONTs

*   **ALWAYS** resolve all lint errors and warnings after any code modification.
*   **PREFER** Dart 3.10's sealed classes, enums, and pattern matching patterns where it makes sense (e.g. platform-specific surface targets or specialized device status variants).
*   **ALWAYS** update the "Iterations" section after each iteration and including the important architectural decisions, reasoning and considerations made during the iteration.

---

## Iterative Development Strategy

We will use an iterative development strategy to build the `reactor_wgpu` library. This strategy is based on the principle of continuous improvement and incremental progress, where each iteration builds upon the previous one. The strategy is as follows:

1. **Scaffolding**
   - Create the basic project structure
   - Set up the build system
   - Create the documentation

2. **Lowest Foundational Abstraction**
   - Identify the lowest foundational abstraction
   - Brainstorm with LLM on how to map the abstraction to Reactor's component model and lifecycle states until both author and llm agree on the best way to map the abstraction. Focus on learning about the abstraction's inner workings, architecture, and how it works and how it enables the next level of abstraction reaching the final goal.
   - Implement the abstraction
   - Test the abstraction

3. **Next Level Abstraction**
   - Identify the next level abstraction
   - Implement the abstraction
   - Test the abstraction
   - Refactor the previous abstraction to use the new abstraction

4. **Repeat**
   - Repeat step 3 until all abstractions are implemented
   - Test the entire library

## Core Abstractions (GPUX / WebGPU to Reactor)

When building this library, map WebGPU/gpux abstractions to Reactor components and lifecycle states:

1. **Device / Adapter**:
   - WebGPU requires asynchronous requests for `GPUAdapter` and `GPUDevice`.
   - **Reactor Mapping**: A `<GPUDeviceProvider>` component or a `useGPUDevice()` hook that handles this async initialization. It provides the `GPUDevice` via Reactor context to downstream components.

2. **Presentation Surface**:
   - Frames must be presented onto a surface (canvas on web, native window texture on mobile/desktop).
   - **Reactor Mapping**: A `<GpuSurface>` or `<GPUCanvas>` component that configures the target texture format and size, and provides context for render passes.

3. **Pipelines (Render & Compute)**:
   - Defining shaders, vertex inputs, fragments, and binding layouts.
   - **Reactor Mapping**: `<GPURenderPipeline>` or `<GPUComputePipeline>` components. They register shaders (WGSL/SPIR-V) and layout specifications on the device.

4. **Resources (Buffers & Bind Groups)**:
   - GPU memory buffers (vertex, index, uniform) and textures, grouped in bind groups.
   - **Reactor Mapping**: `<GPUBuffer>`, `<GPUTexture>`, and `<GPUBindGroup>` components that allocate resources and automatically update them in GPU memory when their React properties/props change.

5. **Passes & Render Loop**:
   - Encoding commands into a command buffer via render or compute passes, then submitting to the GPU queue.
   - **Reactor Mapping**: A render cycle hook (e.g., `useRenderFrame`) or component hierarchy where child components register draw calls, and a coordinator submits them at the end of the commit phase.

---

## Iterations

### Iterations So Far
- `[x]` Scaffolding the `reactor_wgpu` package (`pubspec.yaml`, `analysis_options.yaml`, and library entrypoint).
- `[x]` Creating the Agentic Skill/Workflow instructions (`agent_instructions.md`) and registering it as a Knowledge Item.
- `[x]` Phase 1: Device Initialization & Context (Created `<GPUDeviceProvider>` context provider and `useGPUDevice()` hook with loading/error fallbacks).
- `[x]` Phase 2: Canvas Presentation Surface (Implemented `<GpuSurface>`, `GpuSurfaceTarget` swapchain-operator abstraction, and platform conditional setups). Superseded by Phase 2.6 refactor — see below.
- `[x]` Phase 2.5: Multiplatform Example App (Solid background color clearance on both Web and macOS native using `TextureSurfaceTarget` and pure `dart:ui` compositing).
  * **Architectural Decisions & Reasoning**:
    1. **Unified Abstraction (`GpuSurface`)**: Selected `GpuSurface` rather than `GPUCanvas` to align with platform-agnostic graphics nomenclature and avoid HTML5-centric naming bias.
    2. **Directory Cleanliness**: Renamed subfolder from `canvas/` to `surface/` to match unified naming.
    3. **Platform-Agnostic Compilation**: Isolated native FFI calls (`package:wgpu/wgpu_ffi.dart`) and web JS interop calls (`package:gpuweb_js/gpuweb_js.dart`) strictly within conditionally-loaded files. (Refined in Phase 2.6 — see below.)
    4. **Type-Safe Targets (`GpuSurfaceTarget`)**: Rejected generic `Object?` targets in favor of explicit per-platform target classes (`NativeSurfaceTarget`, `WebSurfaceTarget`, `TextureSurfaceTarget`, `MockSurfaceTarget`) plus a mock-view fallback. Kept `WebSurfaceTarget.canvas` as an `Object` reference in shared code, casting only inside web-only ops, for Dart VM runtime test safety. (Restructured in Phase 2.6 — see below.)
    5. **On-Demand Resource Allocation**: Optimized depth/stencil buffer allocations so that if `depthStencilFormat` is omitted (`null`), no GPU texture resources are allocated.
    6. **Decoupled Compositing via `TextureSurfaceTarget`**: Introduced a first-class `TextureSurfaceTarget` that accepts `getTextureView` and `present` callbacks. This keeps the core GPU engine decoupled from the UI/widget framework while enabling native compositing.
    7. **Layered `dart:ui` Scene Compositing**: Modified the `View` class in `reactor_ui` to support drawing background textures directly in `ui.SceneBuilder.addTexture` under the UI layout layer. This enables zero-copy `IOSurface` composition on Apple platforms and avoids drawing conflicts on the same window surface. *(This was a single, root-only, bottom-layer monkey-patch (`View.backgroundTextureId` / `backgroundTextureSize` / `View.repaint()`); superseded by Phase 2.7's first-class `Texture` widget + scene-walk — see below.)*
    8. **Decoupled Frame Schedulers**: Drove the frame loop on Web using browser `requestAnimationFrame` and on macOS native using persistent `dart:ui` frame callbacks.
- `[x]` Phase 2.6: Surface Layer Refactor (Combined `GpuSurfaceTarget` + `GpuSurfaceManager` into a single swapchain-operator abstraction; renamed per-frame state to `SurfaceFrame`; removed the manager layer entirely).
  * **Architectural Decisions & Reasoning**:
    1. **Target IS the Manager (`GpuSurfaceTarget`)**: Folded the platform manager into the target itself. The target now directly implements `configure` / `acquireTextureView` / `present` / `dispose`. Eliminated the redundant `GpuSurfaceManager` class, its interface file, the `createSurfaceManager()` factory, and the three per-platform manager impl files. Removed the triple `is`-switch dispatch that was duplicated across every manager; platform dispatch now lives in the type hierarchy via conditional imports. `TextureSurfaceTarget` stopped being a passthrough and directly implements the interface.
    2. **Per-Frame State Renamed (`SurfaceFrame`)**: Renamed `GpuSurfaceContext` → `SurfaceFrame` and the hook `useGpuSurfaceContext()` → `useSurfaceFrame()` to disambiguate from Reactor's context-propagation mechanism (also called "context"). `SurfaceFrame` is the *value* (color view, depth view, dims, `present` callback); the Reactor context token `surfaceFrameContext` is the *propagation mechanism*. Renamed the `swap` callback → `present` (reads truer: "I'm done, show it").
    3. **Two Independent Conditional Imports**: All four target classes (`NativeSurfaceTarget`, `WebSurfaceTarget`, `TextureSurfaceTarget`, `MockSurfaceTarget`) live in the shared `surface_target.dart` so they're always resolvable under any platform's analyzer (preserves the property the original had). Platform-specific behavior is split into two independent conditional imports — `native_swapchain_ops` (stub + `_native`) and `web_canvas_ops` (stub + `_web`) — so each real impl file contains only its own platform's logic with no cross-platform no-op duplication. The stub branches provide fallbacks so the other platform's ops are always resolvable. Platform-only context objects (e.g. web `WebGpuCanvasContext`) are held as opaque `Object?` in shared code.
    4. **Borrowed-and-Disposed Target Ownership**: `<GpuSurface>` borrows the target prop for its lifetime: `configure` runs on device/format/dimension/target change, `dispose` runs on target replacement or unmount. Targets only release resources they themselves create, so this is safe for `TextureSurfaceTarget` (caller owns the `WgpuTextureController`; its `configure`/`dispose` are no-ops) — unchanged behavior, one fewer indirection.
    5. **`NativeSurfaceTarget` Mock Degradation**: When the bound `GpuDevice` is not a `WgpuDevice` (e.g. a fake device in tests), `NativeSurfaceTarget` degrades to returning a `MockGpuTextureView`, preserving the test-path behavior previously handled by the manager.
    6. **`RenderTarget` Reserved for Phase 9**: Considered renaming the presentable-surface abstraction to `RenderTarget`, but rejected it: "render target" in D3D/Metal specifically means a *renderable texture* (often off-screen), and Phase 9's virtual passes / shadow maps / G-buffers need that term. Kept `Surface` (matches WebGPU nomenclature; the package is `reactor_wgpu`) and reserved `RenderTarget` for Phase 9 off-screen pass targets.
  * **Files (final)**: `lib/src/surface/{surface_target.dart, surface_frame.dart, gpu_surface.dart, native_swapchain_ops.dart, native_swapchain_ops_native.dart, web_canvas_ops.dart, web_canvas_ops_web.dart}`.
- `[x]` Phase 2.6.1: Web Lifecycle-Channel Noise Fix (Short-term). Added `WidgetsFlutterBinding.ensureInitialized()` as the first line of `example/basic/lib/main_web.dart`'s `main()` so the Flutter web binding registers its `flutter/lifecycle` channel listener before the engine emits bootstrap lifecycle messages, suppressing the `ChannelBuffers` discarded-message warning. Mirrors the native entrypoint. The longer-term pure-Dart web bootstrap fix is tracked as the "Go Flutter-free on Web targets" roadmap item below.
- `[x]` **Phase 2.7: reactor_ui Scene Compositing & `Texture` Widget** (IMPLEMENTED 2026-06-19, per the agreed design — no re-brainstorming). reactor_ui only; no reactor_wgpu dependency.
  * ⓘ **SUPERSEDED (2026-06-20) by Phase 2.9** — the `TextureLayoutData` / `ScenePlan` / scene-walk / `Texture` widget was **reverted** in favor of a right-sized single-background View API + a native-only `GpuCanvas` widget. The generalized scene-walk (multiple textures, segment breaks, transform elevation) was speculative — the real use case is *one* GPU render target as the View's bottom layer + HUD overlay. The new design keeps `GpuCanvasLayoutData(textureId, frameSeq)` value equality driving the untouched layout bail (the same reactive mechanism), but drops the `ScenePlan`/`SceneOp` hierarchy entirely (single `addTexture`-then-`addPicture`, no recursion). See the Phase 2.9 entry below. The decisions/reasoning below remain valuable as the *why* behind the frameSeq/LayoutData mechanism that survives in Phase 2.9.
  * **What landed:** first-class `Texture` widget that composites a live external/GPU texture as a zero-copy scene-level `SceneBuilder.addTexture` layer, plus a full scene-walk rewrite of `View.updateLayout` that replaces the old "record one `ui.Picture` + `renderPicture`" composite with a `SceneBuilder` walk interleaving `addPicture` picture segments, `addTexture` texture layers, and `pushOpacity`/`pushTransform` composited layers. The monkey-patched `View.backgroundTextureId` / `backgroundTextureSize` / `View.repaint()` / `_lastPicture` / texture early-return hack are all deleted.
  * **Architectural Decisions & Reasoning (implementation-level):**
    1. **Pure logical scene plan + trivial physical renderer.** Extracted a `ScenePlan` (`SceneOp` sealed hierarchy: `PushOpacityOp` / `PushTransformOp` / `AddPictureOp` / `AddTextureOp` / `PopOp`) that is fully unit-testable. The plan is expressed in **logical** coordinates (and logical transform matrices) relative to each op's enclosing scene frame; `renderScenePlan` is the thin glue that multiplies offsets/sizes by the device-pixel ratio and converts transform matrices to physical space before applying them to a real `SceneBuilder`. This cleanly separates testability (assert the plan, no GPU) from engine application.
    2. **Segment-relative picture recording.** Each contiguous texture-free run of painted content is recorded into one `ui.Picture` segment with `canvas.scale(ratio)` baked in (physical-pixel content), painted at positions **relative to the segment origin**; the segment is placed via `addPicture(origin × ratio)`. This mirrors how `RepaintBoundary` already records (relative to its origin, placed at its offset) — so `RepaintBoundary` is **unchanged** and draws its cached picture into a segment via its `Painter`. `View.paintNode` is **kept as a static helper** (still used by `RepaintBoundary`, `developer.dart`'s `captureComponentAsImage`, and `opacity_test`); only the `updateLayout` composite was rewritten.
    3. **Segmentation triggers.** A texture node (data is `TextureLayoutData`) is a leaf → flush the current segment, emit `AddTextureOp`. `isLayer || opacity < 1.0` → flush, `PushOpacityOp`, recurse in a new frame, `Pop` (decision 3: drop the expensive `saveLayer` for a cheap composited `pushOpacity`; no implicit clip, which `Layer` never relied on). A `transform` elevates to a scene `PushTransformOp` **only if** its subtree contains a scene-scope node (texture or nested opacity/layer) — so nested scene ops compose correctly; a texture-free transform stays an in-canvas `save`/`translate`/`transform`/`restore` (fast path = today's single-picture behavior, no perf hit). "Textures inside transforms fall out for free."
    4. **Transform→physical matrix conversion lives in the renderer.** `renderScenePlan` builds `translate(origin×r) · (S·M·S⁻¹)` where `S = diag(r,r,1)`, converting the logical `Layout.transform` to the physical 4×4 `pushTransform` expects, with inner content (logical, relative to the push frame) landing at `origin×r + (M·inner)×r` — exactly matching the legacy in-canvas `translate(origin)·M·translate(-origin)` applied to absolute coords. Keeping this conversion in the renderer keeps the plan logical/pure.
    5. **`RepaintBoundary` + texture correctness.** A `paintChildren == false` boundary normally draws its cached picture and stops, but a cached picture cannot hold a live texture. So if the boundary's preserved subtree contains a texture, the walk falls back to walking the children (segmenting) instead of using the cached painter — the cached picture's transparent "hole" shows the composited texture through. Opacity/`saveLayer` inside a `RepaintBoundary` stays baked into its cached picture (a snapshot can't push scene layers); decision 3's "drop saveLayer" applies to the live composite path, not to explicit cached snapshots.
    6. **Zero-recompute/zero-repaint via the untouched bail.** `View.updateLayout`'s `if (layout == _layout) return` is pristine and now a bare `return` (the old texture re-render hack is gone — texture-content change is driven by `frameId`, so a bail genuinely means nothing changed, including no new texture frame). `Layout.==` already includes `data == other.data`; `TextureLayoutData` has value equality on `(textureId, frameId)`, so a `frameId` bump ⇒ `Layout` inequality ⇒ composite, and an unchanged frame ⇒ equality ⇒ bail ⇒ zero repaint. A texture-content change is treated as the *same kind of event as a button recolor* — a value change in the layout descriptor.
    7. **Composite seam renamed `renderPicture(ui.Picture)` → `renderScene(ui.Scene)`.** Test doubles (`TestView`, `MockView`) and `screen_diff_test` updated to override/inspect `renderScene` / `lastRenderedScene` (`Scene.toImage` instead of `Picture.toImage`). `paint_bypass_test`'s bail assertion (renderCount stays 1 on reassemble) still holds.
    8. **Web split scoped to composite emission, via conditional import.** `composeTextureLayer` lives in `widgets/texture.dart` with a `dart.library.js_interop` conditional: native → `SceneBuilder.addTexture`; web → `throw UnimplementedError` (+ TODO) until the `dart:ui_web` `createImageFromTextureSource` image path (Phase 2.8 Web sub-phase). The `TextureLayoutData`/`TextureSource`/`Texture` interface is identical across platforms; only the composite emission differs. *(Post-2.8 streamlining: `composeTextureLayer` + `texture_composite_{native,web}.dart` were deleted and `addTexture` inlined directly into `scene_plan.dart`'s `AddTextureOp` case; and the Phase 2.8 Web sub-phase moved the platform split *up* to a conditional export of the `Texture`/`TextureSource` impl, deleting `services/texture_source.dart`. See the Phase 2.8 Web sub-phase entry below — and note its ⚠ course-correction.)*
    9. **`_subtreeHasSceneScope` / `_subtreeHasTexture` pre-checks** decide transform elevation and boundary fallback. These are O(subtree) recursive scans (memoizable via `Expando` in a future pass if deep transform-heavy trees show up); acceptable for Phase 2.7 since the layout bail prevents recompute when unchanged.
  * **Files (final, reactor_ui):**
    - `lib/src/builtins.dart` — `TextureLayoutData extends LayoutData` (`{int textureId; int frameId}` + value equality).
    - `lib/src/services/texture_source.dart` (new) — `TextureSource` abstract (`int get textureId`); identity-only, no freshness/Listenable.
    - `lib/src/services/scene_plan.dart` (new) — `SceneOp` sealed hierarchy, `ScenePlan`, `buildScenePlan(Layout, ThemeData, ratio)`, `renderScenePlan(ScenePlan, SceneBuilder, ratio)`, `_physicalTransform`.
    - `lib/src/widgets/texture.dart` (new) — `Texture` widget (`(TextureSource source, int frame)` → `Render` emitting `Layout(data: TextureLayoutData(textureId, frame))`, no painter) + `composeTextureLayer` conditional dispatch.
    - `lib/src/widgets/texture_composite_native.dart` (new) — `addTexture` impl.
    - `lib/src/widgets/texture_composite_web.dart` (new) — `UnimplementedError` stub.
    - `lib/src/services/view.dart` — scene-walk rewrite of `updateLayout` (`buildScenePlan` → `renderScenePlan` → `renderScene`); deleted `backgroundTextureId`/`backgroundTextureSize`/`repaint()`/`_lastPicture`/`renderPicture`; kept the bail + `paintNode` static helper; new `renderScene(ui.Scene)`.
    - `lib/src/testing/test_view.dart` — `renderPicture`/`lastRenderedPicture` → `renderScene`/`lastRenderedScene`.
    - `lib/reactor_ui.dart` — exports `scene_plan.dart`, `texture_source.dart`, `widgets/texture.dart`.
    - `test/texture_scene_test.dart` (new) — `MockTextureSource` + plan/bail tests: (a) `AddTextureOp` offset/size + `PushTransformOp`/`Pop` around a transformed texture; (d) texture-free UI ⇒ single `AddPictureOp`, texture-free `Transform` stays in-canvas, `Layer` ⇒ `PushOpacity`/`Pop`; (b) equal-frame ⇒ bail (no re-composite), (c) `frameId` bump ⇒ re-composite.
    - `test/paint_bypass_test.dart`, `test/screen_diff_test.dart` — updated for `renderScene`/`lastRenderedScene`.
  * **Status:** `dart analyze` clean; all 105 `flutter test` pass (99 pre-existing + 6 new). **`example/basic` (reactor_wgpu) interim-migrated** to the new primitives (see the Phase 2.7 example-migration note below) so it compiles and runs against the new scene-walk; the `reactor_wgpu` *library* `lib/` does not depend on `reactor_ui` and remains clean.
  * **Example migration (`example/basic`): unified to a single `main.dart`** — see the Phase 2.8 Web sub-phase entry below for the full unification (native + web now share one `main.dart` entrypoint; `main_web.dart` is deleted). The native path replaced the deleted `View.backgroundTextureId`/`backgroundTextureSize`/`View.repaint()` glue with the Phase 2.7 `Texture` widget: a local interim `WgpuTextureSource implements TextureSource` (`int get textureId => controller.textureId ?? 0`) adapts the `WgpuTextureController` to reactor_ui's `TextureSource` seam (canonical home: planned `reactor_ui_wgpu` / `GpuViewport`, Phase 2.8). The shared `GpuRenderer` holds `useState<int>(frame)`, bumps it in `useFrame` after each `renderGpuFrame` (same-reconciler topology, decision 8 — `useFrame`'s ref-stored callback avoids stale closures), and renders a `Stack` with `Texture(source, frame)` as the bottom layer and the HUD overlaid on top. `TextureSurfaceTarget` / `renderGpuFrame` unchanged (the `markFrameAvailableSync` engine contract is still needed on native).

- `[x]` **Phase 2.8 Web sub-phase: web `Texture` composite via `createImageFromTextureSource` + unified `main.dart`** (IMPLEMENTED 2026-06-19). reactor_ui + example only. Unifies native and web onto a single `render(...)` (reactor_ui / `dart:ui`) entrypoint; `main_web.dart` (reactor_dom) is deleted. Run web with `flutter run -d chrome -t lib/main.dart`.
  * ⓘ **REVERTED (2026-06-20) — see Phase 2.9.** The `createImageFromTextureSource` web unification (a per-frame GPU copy, not zero-copy) was reverted. Web is now pure-Dart `reactor_dom` + raw DOM `<canvas>` + `WebSurfaceTarget` (browser DOM compositor — genuinely zero-copy), built with `dart compile js` (no Flutter web engine). Native is `main.dart` (reactor_ui + `GpuCanvas`); web is `main_web.dart` (reactor_dom). The unified `main.dart` / conditional `PlatformGpuSurfaceController` / `texture_widget_impl_web.dart` are all deleted. The details below remain as history.
  * ⚠ **COURSE-CORRECTION PENDING (2026-06-19).** Subsequent engine-source investigation found this web path is **NOT zero-copy** — see the "Web zero-copy course correction" roadmap item under "Iterations To Do" for the finding, the recommended revert, and the Method 2 alternative. The code below is what's currently in the tree (green, runs in Chrome) and is recorded here as history; a decision to revert is pending. The direction ultimately aligns with the existing "Go Flutter-free on Web targets" roadmap item (web = reactor_dom + DOM canvas, browser-composited, genuinely zero-copy).
  * **What landed:**
    - reactor_ui's `Texture`/`TextureSource` became **platform-conditional via a conditional export** in `widgets/texture.dart`. Native (`dart.library.io`) keeps the Phase 2.7 zero-copy `addTexture` path; web (`dart.library.js_interop`) samples the WebGPU canvas into a `ui.Image` via `dart:ui_web`'s `createImageFromTextureSource` → `Canvas.drawImage` into a picture segment (`AddPictureOp`). `composeTextureLayer` was deleted in the post-2.8 streamlining; `addTexture` is inlined in `scene_plan.dart`'s `AddTextureOp` case (native-only; web never produces an `AddTextureOp`).
    - The example collapsed to one `main.dart` (shared `App`/`GpuRenderer`/HUD + `render()`), with a **conditional `PlatformGpuSurfaceController`** (stub default + `_native` + `_web`) isolating the only genuinely platform-specific work (surface-target + `TextureSource` construction). `main_web.dart` deleted; `reactor_dom` dep removed from the example; `web/index.html` switched from the hand-rolled reactor-dom bootstrap to the Flutter-web `flutter_bootstrap.js` template.
  * **Architectural Decisions & Reasoning (implementation-level):**
    1. **Conditional `TextureSource` shape, NOT a unified interface** (refines the old AGENTS claim that "the interface is identical; only composite emission differs"). Native identity is an `int textureId`; web identity is an `HTMLCanvasElement` (+ width/height). Forcing one shared interface would pollute it with a dummy `textureId` on web (and a cast). So the *names* (`Texture`, `TextureSource`) are identical across platforms — consumer code `Texture(source: source, frame: frame)` is platform-agnostic — but the `TextureSource` *shape* and the composite path (scene-layer `addTexture` vs picture `drawImage`) genuinely differ. The scene-walk (`scene_plan.dart`) stays platform-agnostic: it already handles both `Painter`s and `TextureLayoutData` uniformly; web never produces a `TextureLayoutData`/`AddTextureOp`.
    2. **Web `Texture` is stateful (async image cache, ~1-frame latency).** canvas-kit's `createImageFromTextureSource` is **async** under the safe `transferOwnership: false` (it `await`s `createImageBitmap` — verified in `engine/.../canvaskit/renderer.dart`). So the web `Texture` (a `Component`/`StatelessWidget` using hooks) holds `useState<ui.Image?>`, a `useEffect` keyed on `frame` kicks off the resolve, and a **generation guard** discards stale async resolves (newest-frame-wins) + disposes old images to avoid leaks. The composite is triggered by the resolved image changing the painter (a value change in the layout descriptor) — the same `Layout.==` mechanism as native, not a side channel. Inherent ~1-frame latency vs native zero-copy; `transferOwnership: true` (sync) is a future optimization but its ownership semantics on a reused canvas are undocumented/risky — flagged as TODO.
    3. **Off-DOM canvas created in Dart.** Web's `HTMLCanvasElement` is `document.createElement('canvas')`, **not attached to the DOM** — purely a WebGPU render target (`WebSurfaceTarget` configures its `GPUCanvasContext`); its pixels are pulled into `dart:ui` by `createImageFromTextureSource`. Frees us from the old `index.html` `#gpu-canvas`/`#root` coupling.
    4. **No reactor_ui stub pattern needed.** Under **Flutter** analysis, `dart:ui_web` + `package:web` resolve on native (sky_engine provides them) — the earlier failure was pure `dart analyze` without Flutter. So the web impl file imports them directly; only a `web` pubspec dep was added. (Caveat: the analyzer analyzes the *non-taken* branch of conditional import/export on the host platform — verified empirically — so both impl files must be host-analyzable. They are: native impl uses only `dart:ui`+reactor_ui; web impl uses `dart:ui_web`+`package:web`, both Flutter-resolvable on native.)
    5. **`flutter_wgpu` is NOT web-analyzable** (imports `dart:io` + `wgpu_ffi`/FFFI at top level), while `package:web`/`dart:ui_web` ARE native-analyzable under Flutter — an asymmetry. Consequence: the example's native controller (imports `flutter_wgpu`) fails *web* analysis, but `flutter run -d chrome` compiles fine (the non-taken native branch is excluded at web compile). This matches the `wgpu` package's existing property (its native ops import `dart:ffi`, also not web-analyzable); the project guarantees host-platform (`flutter analyze` on mac) clean, same as before.
    6. **Cross-platform `TextureSource` analyzability shim.** On mac analysis, reactor_ui's conditional `TextureSource` resolves to the **native** shape (`int textureId`), so the example's web-branch `WebTextureSource` (canvas-based) must ALSO provide a no-op `textureId => 0` to satisfy `implements TextureSource` under mac analysis. That member is an override on native but NOT on web → `@override` can't be applied uniformly → resolved with a single documented `// ignore: annotate_overrides` (the lint genuinely can't be satisfied across platform-conditional interfaces). The `textureId` shim is never read on web.
    7. **Timing caveat for dynamic content.** On web, `createImageFromTextureSource(canvas)` samples the canvas's current content; WebGPU `queue.submit` is async, so for *dynamic* content the sampled image can lag a frame. For the basic example (solid color) this is invisible. Dynamic-content timing (vs native's `markFrameAvailableSync`) is deferred to a later iteration when the example moves past solid-clear.
  * **Files (final):**
    - reactor_ui: `widgets/texture.dart` (conditional export of impl + `composeTextureLayer`); `widgets/texture_widget_impl_native.dart` (native `Texture` + `TextureSource{int textureId}`); `widgets/texture_widget_impl_web.dart` (web `Texture` + `TextureSource{HTMLCanvasElement,int,int}` + `_WebTexturePainter` + async image cache); deleted `services/texture_source.dart` (interface moved into the conditional impls); added `web` dep.
    - example: `lib/main.dart` (unified — `App`/`GpuRenderer`/`GpuHUD` + `render()`); `lib/platform_gpu_surface_controller.dart` (stub default); `lib/platform_gpu_surface_controller_native.dart` (`WgpuTextureSource` + native controller); `lib/platform_gpu_surface_controller_web.dart` (`WebTextureSource` + web controller); deleted `lib/main_web.dart`; `web/index.html` → Flutter-web template; removed `reactor_dom` dep.
  * **Status:** `flutter analyze` clean (ui + wgpu); all 105 `flutter test` pass. `flutter build web -t lib/main.dart` succeeds (wasm dry run passes). `flutter run -d chrome -t lib/main.dart` launches and runs in Chrome without exceptions (debug service connects, runs from `main.dart`). Native (`flutter run -d macos -t lib/main.dart`) continues to display the dark-blue background. **Web `Texture` widget unit test deferred** — it imports `dart:ui_web` (unavailable under VM `flutter test`); needs `flutter test --platform chrome` infra, validated instead via the running example.

- `[x]` **Phase 2.9: Three-Mode Architecture & `GpuCanvas` Background API** (IMPLEMENTED 2026-06-20). Reverts the Phase 2.8 web unification; supersedes the Phase 2.7 scene-walk with a right-sized single-background View API. Establishes the three explicit deployment modes that `reactor_wgpu` now serves, and the honest platform asymmetry (no forced cross-mode unification — the Phase 2.8 lesson).
  * **The three modes:**
    1. **Web (reactor_dom HUD):** reactor_wgpu targets a DOM `<canvas>` via `WebSurfaceTarget`; the HUD is reactor_dom DOM siblings; the **browser compositor** layers them (genuinely zero-copy, no GPU→CPU copy, no `addTexture`, no `GpuCanvas`). `present` is a no-op (browser presents).
    2. **Native, no HUD (pure-Dart reactor_wgpu):** reactor_wgpu targets a native window via `NativeSurfaceTarget` (FFI swapchain); `present` is the OS swap. No reactor_ui, no `dart:ui`. (Example deferred — `NativeSurfaceTarget` FFI swapchain is future work; the architecture expresses it as "a different `target` prop.")
    3. **Native, w/ HUD (reactor_ui + `addTexture`):** reactor_wgpu renders to an off-screen texture via `TextureSurfaceTarget`; reactor_ui composites it as the View's background via `SceneBuilder.addTexture` (zero-copy, CoreAnimation/DirectComposition layer composite — exactly how Flutter's built-in `Texture` widget works for video/camera). `present` is a frame-available signal. **This is the only mode with two cooperating subsystems**, coordinated by a `frameSeq` value flowing through Reactor state.
  * **Architectural Decisions & Reasoning:**
    1. **`reactor_wgpu` is UI-agnostic and never composites.** It renders to a `GpuSurfaceTarget` and signals via `present`; the composite — when one is authored in our code — lives in the UI layer (reactor_ui's `addTexture`), never in reactor_wgpu. `GpuSurface` imports only `gpux` + reactor_core (no `dart:ui`/`reactor_ui`/`reactor_dom`/`flutter_wgpu`). This invariant is what makes the pure-native (no-HUD) mode expressible at all. The `present` contract is documented as "platform-defined, never an authored composite" (no-op / OS-swap / signal).
    2. **`GpuSurfaceTarget` is `sealed` with `final` subclasses** (`WebSurfaceTarget`/`NativeSurfaceTarget`/`TextureSurfaceTarget`/`MockSurfaceTarget`) — a closed set, one per mode, giving exhaustiveness for tests/callers (per the project's sealed-class DO). *Rejected:* a cross-mode `TextureSource` interface unifying native+web (the Phase 2.8 trap — forced web to mimic native's scene-layer path via `createImageFromTextureSource`, breaking zero-copy). `TextureSource { int get textureId }` is **native-only**, in reactor_ui.
    3. **The View "background" API is right-sized to ONE background, not a generalized scene-walk.** The View inspects its reduced `Layout` tree for a `GpuCanvasLayoutData` node (`findBackground`, `@visibleForTesting`); if present (at most one), the composite is a single `addTexture(textureId, rect)` first, then `addPicture(hudPicture)` — two ops, fixed order, no recursion. *Rejected (Phase 2.7's over-design):* `ScenePlan`/`SceneOp` sealed hierarchy, segment breaks, `_subtreeHasTexture`/`_subtreeHasSceneScope` pre-checks, transform elevation — speculative generality for "multiple GPU viewports between buttons" that isn't the use case. The composite seam unified on `renderScene(ui.Scene)` (deleted `renderPicture`); `TestView`/`MockView`/`screen_diff_test`/`itshover`/`text` updated to `lastRenderedScene`/`scene.toImage`.
    4. **`GpuCanvasLayoutData(textureId, frameSeq)` is a `LayoutData` with value equality; the View's bail is UNTOUCHED.** A `frameSeq` bump ⇒ `LayoutData` inequality ⇒ `Layout` inequality ⇒ bail fails ⇒ re-composite; `frameSeq` unchanged ⇒ bail holds ⇒ quiescent. A GPU frame change is the *same kind of event as a button recolor* — a value change in the layout descriptor, not a side-channel timing exception. (Same mechanism as Phase 2.7's `TextureLayoutData`; renamed and the scene-walk dropped.)
    5. **`GpuCanvas` is the unified reactive widget for the native-w/HUD mode** (local to the example for now; canonical home: future `reactor_ui_wgpu` adapter). It hosts the GPU hierarchy (`child` = `GpuSurface(... GpuFrameRunner(...))`), holds `frameSeq` via `useReducer` (stable dispatch, no stale-closure risk across frames), provides a `bumpFrame` callback via context, and emits `Layout(data: GpuCanvasLayoutData(source.textureId, frameSeq))` via a `Render`/`measure`. `GpuFrameRunner` (native) drives the loop with `useFrame` (reactor_ui's `dart:ui` MotionDriver) — runs `renderGpuFrame` then `bumpFrame()` in the same tick (one reconcile pass). *Rejected:* a separate non-visual `<GpuSurface>` sibling + `<Background>` visual widget (two components) — collapsed into one unified widget whose GPU subtree is its child, per the agreed reframe. *Note:* the basic example runs a continuous render loop (useFrame ticks every frame ⇒ frameSeq bumps every frame ⇒ 60fps re-composite). True quiescence for a static scene would gate `useFrame` on `active: <has animation>` — a future refinement; the architectural property (idle when nothing ticks) holds and is unit-tested in `gpu_canvas_test.dart`.
    6. **Web frame loop is reconcile-driven, not `useFrame`.** reactor_dom lacks reactor_ui's abstractions (no `MotionDriver`/`useFrame`). The reconciler is bootstrapped with `onNeedUpdate: (r) => requestAnimationFrame(() => r.reconcile())` — rAF-driven. For the static solid-clear example, the GPU frame renders once on mount (via `useEffect` when the color view is ready), then the system is quiescent (the browser keeps presenting the last frame). Future animation advances state ⇒ dirty ⇒ rAF ⇒ reconcile ⇒ re-render. `WebGpuFrameRunner` uses `useEffect` (not `useFrame`).
    7. **Web is built with `dart compile js`, not `flutter build web`.** `main_web.dart` is pure-Dart (reactor_dom + `package:web` + reactor_wgpu; no Flutter). `web/index.html` references `main_web.dart.js` directly (no `flutter_bootstrap.js`). Verified: `dart compile js lib/main_web.dart` succeeds (340KB JS). This achieves the "Go Flutter-free on Web targets" roadmap direction. (Native `main.dart` still uses Flutter — `WidgetsFlutterBinding` + reactor_ui's `render()` / `PlatformHost` / `FlutterView`.)
    8. **`GpuDeviceState` ADT was already covered** by reactor_core's `useAsync`/`AsyncLoading`/`AsyncError`/`AsyncData` (sealed, exhaustive `switch` dispatch in `GPUDeviceProvider`). No new ADT was needed — the planned `GpuDeviceState` sealed class was redundant.
  * **Files (final):**
    - reactor_ui: `lib/src/builtins.dart` (`GpuCanvasLayoutData extends LayoutData`); `lib/src/services/texture_source.dart` (new, native-only `TextureSource { int get textureId }`); `lib/src/services/view.dart` (`findBackground` @visibleForTesting static + `updateLayout` `addTexture`-then-`addPicture` composite + `renderScene` seam; deleted `renderPicture`); `lib/src/testing/test_view.dart` (`renderScene`/`lastRenderedScene`); `lib/reactor_ui.dart` (export `texture_source.dart`); `test/gpu_canvas_test.dart` (new, 9 tests). Updated siblings: `itshover/test/visual_test.dart`, `text/test/screen_diff_test.dart` (`lastRenderedScene`/`scene.toImage`).
    - reactor_wgpu: `lib/src/surface/surface_target.dart` (`sealed class GpuSurfaceTarget` + `final` subclasses + `present` three-mode contract doc). (No structural change to `gpu_surface.dart`/`surface_frame.dart`/`device_provider.dart` — already mode-agnostic.)
    - example/basic: `lib/main.dart` (native — `App`/`GpuHUD`/`main`); `lib/gpu_canvas.dart` (new — `GpuCanvas` + `GpuFrameRunner` + `gpuCanvasBumpFrameContext`); `lib/platform_gpu_surface_controller_native.dart` (async-init controller → `Stack[GpuCanvas, GpuHUD]`); `lib/main_web.dart` (new — reactor_dom + DOM canvas + `WebSurfaceTarget` + `WebGpuFrameRunner` + rAF reconciler); `lib/app.dart` (`renderGpuFrame`, unchanged); `web/index.html` (pure-Dart bootstrap); `pubspec.yaml` (+ `reactor_dom`). Deleted: `platform_gpu_surface_controller.dart`, `platform_gpu_surface_controller_web.dart`.
  * **Status:** `flutter analyze` clean repo-wide; all tests pass (ui 108, wgpu 5, text 6, itshover 339); `dart compile js lib/main_web.dart` succeeds. Native `flutter run -d macos -t lib/main.dart` and web `dart compile js` + serve are the run paths.
- [x] **Phase 2.9.1: View Background Texture Registration Refactor** (IMPLEMENTED 2026-06-21). Optimizes the background compositing path by allowing `GpuCanvas` to register its `textureId` directly on the `View` during the build pass, avoiding recursive layout tree walks.
  * **Architectural Decisions & Reasoning**:
    1. **View-Level Registry (Zero-Recursion)**: The `View` class directly holds the background texture identifier, registered directly by `GpuCanvas` using `useContext(viewContext)` during its build pass. This completely removes the need for recursive layouts and tree traversals (`findBackground` deleted) while preserving a clean fullscreen presentation layout boundary.
    2. **Layout-Bail Preservation**: `GpuCanvas` still outputs `GpuCanvasLayoutData(source.textureId, frameSeq)` in its `Layout` node. This guarantees that when a new frame is rendered and `frameSeq` bumps, tree equality fails and naturally drives the `View.updateLayout` paint and composite pass.
    3. **Unmount Cleanup**: `GpuCanvas` sets up a `useEffect` hook to automatically set `setBackgroundTexture(null)` on the `View` when unmounted, preventing memory/texture leaks.
  * **Files**:
    - reactor_ui: `lib/src/services/view.dart` (added `setBackgroundTexture`/`backgroundTextureId`, simplified `updateLayout` to fullscreen composite, removed `findBackground` / `_findBackground`), `test/gpu_canvas_test.dart` (updated tests to verify registration and compositing).
    - example/basic: `lib/gpu_canvas.dart` (updated `GpuCanvas` to lookup `View` and register/unregister texture).
  * **Status**: `flutter analyze` clean repo-wide; all tests pass.

- [x] **Phase 3: Reactive On-Demand Clearance / Method B** (IMPLEMENTED 2026-06-21). Refactors `reactor_wgpu` to drive GPU frame rendering and composition reactively on-demand instead of running a continuous loop via `GpuFrameRunner` and `useFrame`. This implements **Method B (Gather-Yeet)**, drawing inspiration from the `use.gpu` TS/JS framework.
  * **Architectural Decisions & Reasoning**:
    1. **Gather-Yeet command collection**: Implemented the `GpuRender` component (uses `Gather<GpuCommand>`) and declarative clear component `GPUClear` (yeets a `GpuClearCommand` bottom-up). This allows children components to yield commands reactively.
    2. **Post-Reconcile Side-Effects**: Created `_GpuExecutor` which runs WebGPU cleared/draw commands inside `useEffect` during the reconciler's effect phase. This guarantees side-effects run exactly post-reconcile once the fiber tree is fully updated, avoiding glitches.
    3. **Structural Command List Equality**: Wrapped gathered lists in `GpuCommandList` with deep list equality. This allows Reactor's default dependency comparison and bailouts to detect when the gathered commands are identical, ensuring zero redraw passes when static.
    4. **Decoupled Seam & Layout Simplification**: Removed `GpuCanvasLayoutData` and `frameSeq` completely. The visual `GpuCanvas` widget now outputs a plain, data-free `Layout(size)`. In the `View` class, we invalidate the cached layout `_layout = null` when a new `textureId` is registered on the view, guaranteeing a re-composite pass only when the texture changes (e.g., on resize or unmount). For frame-to-frame paint updates, the Flutter engine composites the texture out-of-band, allowing the UI and reconciler to remain completely quiescent.
  * **Files**:
    - reactor_wgpu: `lib/src/render/{gpu_command.dart, gpu_render.dart, gpu_clear.dart}` (new core rendering components), `lib/reactor_wgpu.dart` (exported new files).
    - reactor_ui: `lib/src/builtins.dart` (removed `GpuCanvasLayoutData` class), `lib/src/services/view.dart` (updated `setBackgroundTexture` to invalidate layout cache, updated comments), `test/gpu_canvas_test.dart` (updated tests to assert direct layout cache invalidation and remove `GpuCanvasLayoutData` mock nodes).
    - example/basic: `lib/platform_gpu_surface_controller_native.dart` (replaced `GpuFrameRunner` with `<GpuRender><GPUClear/></GpuRender>`), `lib/main_web.dart` (replaced `WebGpuFrameRunner` with `<GpuRender><GPUClear/></GpuRender>`, deleted `WebGpuFrameRunner`), `lib/gpu_canvas.dart` (simplified, removed tick context and GpuCanvasLayoutData), `lib/app.dart` [DELETED].
  * **Status**: `flutter analyze` clean repo-wide; all tests pass (ui 108, wgpu 5, core 66, itshover 339, text 6); web targets compile to JS successfully.

- [x] **Phase 3.1: Portal & Resize Integration** (IMPLEMENTED 2026-06-21). Integrates the `Portal`, `Quote`, `Unquote`, and `Signal` mechanism into `GpuCanvas` to allow visual decoupling of the GPU component hierarchy. Also refactors `PlatformGpuSurfaceController` to handle View resize reactively via `controller.resize` within `useEffect`.
  * **Architectural Decisions & Reasoning**:
    1. **Decoupled Visual Hierarchy via Portals**: Allowed `GpuCanvas` to act as a portal exit by supporting `Portal? portal` and rendering `Unquote`. This permits the GPU hierarchy (e.g. `GpuSurface`, `GpuRender`) to be defined and updated inside a `Quote` in a separate subtree while compositing into the visual slot of `GpuCanvas`.
    2. **Avoid Recreating Controller on Resize**: Keeping the texture controller initialized exactly once on startup via `useAsync` dependency keys `[device]`. Handled resizing reactively with `controller.resize` in `useEffect` when size changes. This prevents deadlocks/freezes caused by concurrent or rapid FFI initialization/re-registration of texture channels on startup/resize.
    3. **State-Driven GpuSurface**: `GpuSurface` stores `colorView` as a state variable using `useState`. Calling `present()` updates `colorView` and increments `configVersion` to repaint the screen.
    4. **Layout Cache Invalidation on Resize**: Because `GpuCanvas` consumes `constraintsContext`, it is rebuilt on resize and generates a new layout with the updated size. The `View.updateLayout` bails only if the layout size is identical, so it correctly composites the new size.
    5. **Top-Level Test Helpers in Dart**: Defined `LogChild` as a top-level class in `gpu_canvas_test.dart` instead of a nested class to comply with Dart's language restrictions on nested local classes.
  * **Files**:
    - wgpu: `lib/src/surface/gpu_surface.dart` (colorView state and present callback), `lib/src/render/gpu_render.dart` (updated useEffect dependencies to track frame.colorView).
    - example/basic: `lib/gpu_canvas.dart` (updated `GpuCanvas` with `portal`/`Unquote` support), `lib/platform_gpu_surface_controller_native.dart` (resize reactively via useEffect), `test/gpu_canvas_test.dart` (created unit tests covering background texture registration and Quote/Unquote portal integration).
  * **Status**: `flutter analyze` clean repo-wide; all tests pass (ui 107, wgpu 5, core 66, itshover 339, text 6, plus basic example test); web targets compile to JS successfully.

- [x] **Phase 3.2: Native Frame Rendering & Compositing Fix** (IMPLEMENTED 2026-06-22). Resolves a critical rendering issue on native platforms where the screen remains black despite GPU frame presentations completing.
  * **Architectural Decisions & Reasoning**:
    1. **Queue Synchronization**: Modified `_GpuExecutor` in `gpu_render.dart` to await queue synchronization via `device.queue.onSubmittedWorkDone().then(...)` before calling `frame.present()`.
       * *Rationale*: Previously, the command buffer was submitted and presented asynchronously. The Flutter Engine was notified to composite immediately, causing it to render a stale, black texture before the GPU work was complete.
    2. **Explicit Composition Bypass Flag (`_needsComposite`)**: Replaced complex frame-counters and custom notifications with a clean `_needsComposite` boolean flag and standard observer pattern (`notifyListeners()`).
       * *Rationale*: Because the UI layout tree of a static app is identical frame-to-frame, `View.updateLayout`'s optimization bypassed the scene builder composite pass (`layout == _layout`). Calling `view.composite()` sets the bypass flag and notifies listeners to schedule a repaint frame.
    3. **Tuned dependencies in `_GpuExecutor`**: Tracked the presence of the color view (`frame.colorView != null`) in the hook's dependency keys, preventing unnecessary rebuild cycles when swapping back-buffers.
  * **Files**:
    - wgpu: `lib/src/render/gpu_render.dart` (GPU command submission synchronization and effect dependency tuning).
    - reactor_ui: `lib/src/services/view.dart` (added `_needsComposite` flag, `composite()` bypass method, and bypassed caching in `updateLayout`), `test/gpu_canvas_test.dart` (added test case verifying `view.composite()` bypasses layout cache to composite).
    - example/basic: `lib/platform_gpu_surface_controller_native.dart` (updated `TextureSurfaceTarget.present()` callback to call `view.composite()`).
  * **Status**: `flutter analyze` clean repo-wide; all tests pass (ui 107, wgpu 5, core 66, itshover 339, text 6); native desktop app clears background to dark blue correctly.

### Iterations To Do (Roadmap)

#### Web zero-copy course correction (✅ DECIDED & IMPLEMENTED 2026-06-20 — see Phase 2.9)

> **Resolved.** The decision landed: **revert to reactor_dom + DOM `<canvas>`** (the recommended path below). Web is now pure-Dart reactor_dom + `WebSurfaceTarget` (browser DOM compositor — genuinely zero-copy), built with `dart compile js` (no Flutter web engine). The native-w/HUD path kept its `addTexture` composite but via the right-sized `GpuCanvas` background API (not the Phase 2.7 scene-walk). The full implementation + decisions are in the **Phase 2.9** entry under "Iterations So Far". The finding and reasoning below are retained as the rationale record.

> **Context (historical).** The Phase 2.8 Web sub-phase (see "Iterations So Far") unified native + web onto reactor_ui / `dart:ui` by making the web `Texture` sample the WebGPU canvas via `dart:ui_web`'s `createImageFromTextureSource`. Subsequent engine-source investigation found this web path is **NOT zero-copy**, which misaligns with the project's goal of a compositor that interleaves 2D UI and 3D GPU content with **no GPU→CPU copy**.

**The finding (verified in Flutter engine source, both web renderers).** `createImageFromTextureSource(source, {transferOwnership: false})` — the safe default, what shipped — calls `await createImageBitmap(source, …)` on **both** canvas-kit (`engine/.../canvaskit/renderer.dart:233`) and skwasm (`engine/.../skwasm_impl/renderer.dart:465`). `createImageBitmap` allocates a **new** GPU-resident `ImageBitmap` and **copies** the source canvas's current pixels into it — a per-frame snapshot/copy. GPU-resident (not a CPU readback) but still a real copy + allocation, on every frame. The root cause is architectural: Flutter web (canvas-kit) renders the reactor_ui 2D UI into **its own WebGL context**, separate from the WebGPU canvas's GL context; browser sandboxing forbids cross-context texture sharing, so interleaving the two in one scene forces a copy. The ~1-frame latency is a *separate* cost (the async `createImageBitmap` resolve), not the copy itself.

**Hard constraint.** On web, zero-copy ⟹ you must own the composition canvas ⟹ not reactor_ui/canvas-kit. There is no shared-texture bridge between a WebGPU context and Flutter's canvas-kit context.

**`transferOwnership: true` is not a clean fix.** canvas-kit uses `MakeLazyImageFromTextureSourceWithInfo` (a lazy wrap, no upfront copy) — closer to zero-copy, but: (a) ownership semantics on a canvas reused every frame are undocumented/unverified; (b) on skwasm it falls back to `createImageBitmap` for an `HTMLCanvasElement` anyway (`_isTransferable` only lists `ImageBitmap`/`VideoFrame`/`OffscreenCanvas`), so you'd have to render WebGPU to an `OffscreenCanvas` to benefit. Either way it's still a cross-context sample at draw time, not a true shared texture. Not a slam-dunk; flagged as future investigation, not the recommended path.

**Recommended: revert the web unification (aligns with the existing "Go Flutter-free on Web" roadmap item below).** Restore the reactor_dom + DOM `<canvas>` path: the GPU content is a real DOM `<canvas>`, the UI is DOM elements, and the **browser compositor** layers them as separate GPU layers — genuinely zero-copy, no `drawImage` even. This is what `main_web.dart` was before the unification, and it was zero-copy. Reverting also drops the Flutter web engine + its `flutter/lifecycle` bootstrap noise (the Phase 2.6.1 short-term workaround).
  * **Revert scope (example):** restore `lib/main_web.dart` (reactor_dom + `WebSurfaceTarget(canvas)`); revert `lib/main.dart` to native-only (`WgpuTextureController` + `TextureSurfaceTarget` + `WgpuTextureSource` + the Phase 2.7 `GpuRenderer`/HUD); delete the unified `lib/platform_gpu_surface_controller.dart` + `_native.dart` + `_web.dart`; restore `web/index.html` to the reactor-dom bootstrap; restore the `reactor_dom` dep.
  * **Revert scope (reactor_ui):** fold `texture_widget_impl_native.dart` back into a single `texture.dart` (StatelessWidget → `TextureLayoutData` → `addTexture`, as at end of Phase 2.7); delete `texture_widget_impl_web.dart`; restore `services/texture_source.dart` (`TextureSource { int get textureId }`); drop the `web` dep. **Keep** the post-2.8 streamlining (inlined `addTexture` in `scene_plan.dart`; `texture_composite_*.dart` deleted) — native-only and correct regardless of the web decision.

**Alternative (deferred, large): Method 2 — custom WebGPU compositor.** The only path to *fine z-order interleaving* of GPU content and UI on web with no GPU→CPU copy: render the UI to a 2D canvas, `copyExternalImageToTexture` into WebGPU (a GPU-side copy — still no GPU→CPU, but a copy), then composite both textures in a WebGPU render pass with a custom fragment shader (`mix(sceneColor, uiColor, uiColor.a)`). Genuinely zero-CPU-copy. **But:** it means not using reactor_ui for web UI at all — you'd build a second (WebGPU/2D-canvas) UI renderer for web. A real project, not a refactor; only worth it if fine z-interleaving on web becomes a hard requirement.

**Residual limitation (honest).** Even after reverting to reactor_dom/DOM, web's zero-copy composition is **coarse**: the WebGPU canvas is one DOM layer, entirely above or below a given UI region. Web cannot match native's fine-grained "texture as a scene layer between two buttons" without Method 2. For a solid-clear background + HUD overlay (the current example), DOM layering is perfectly fine and zero-copy.

**Decision pending.** The user is thinking before committing to the revert vs. keeping the unified (non-zero-copy) web path vs. Method 2. Code is currently in the unified-web state (green: `flutter analyze` clean, 105 tests pass, `flutter build web` + `flutter run -d chrome` succeed). A session picking this up should re-confirm the direction with the user before editing code.

#### Phase 2.5 (Remaining Checkpoints)
- Evolve the display of the basic example progressively:
  - Phase 5 checkpoint: Rotating color-cycling triangle.
  - Later checkpoints: Shaded meshes, instance particles, etc.
- Implement a floating overlay HUD for runtime parameter tuning:
  - Built using browser DOM/HTML on Web targets.
  - Built using `package:reactor_ui` on macOS (native) targets.
- **Go Flutter-free on Web targets** (✅ ACHIEVED 2026-06-20 — see Phase 2.9): the web build is now pure-Dart, bootstrapped via `dart compile js lib/main_web.dart` (no `flutter build web`, no Flutter web engine). `main_web.dart` uses `reactor_dom` + `package:web` + reactor_wgpu only; `web/index.html` references `main_web.dart.js` directly. The `flutter/lifecycle` bootstrap noise (Phase 2.6.1 workaround) is eliminated entirely. Remaining niceties (a `build.yaml`/make target to automate `dart compile js -o web/main_web.dart.js`; serving for dev) are follow-ups, not blockers.
  - *Original intent (preserved for context):* Drop the `flutter` dependency from the web build and bootstrap via a pure-Dart entrypoint instead of `flutter run -d chrome` / Flutter's `web_entrypoint.dart`. Yields a lighter web bundle; preserves `reactor_dom` + `reactor_core` + WebGPU (`gpuweb_js`) as the only web runtime stack.

#### Phase 2.7: reactor_ui Scene Compositing & `Texture` Widget (✅ IMPLEMENTED 2026-06-19 — see "Iterations So Far" above for decisions & final file layout)

> **Scope (agreed):** dart:ui driven rendering only, ALL platforms. Web `addTexture` is a no-op — see Web note. reactor_dom / pure-`<canvas>` / pure-native targets out of scope; filed below.
>
> **Hard prerequisite.** A `Texture` widget that "lives anywhere in the hierarchy" is impossible unless `View`'s composite step can place a texture as a scene-level layer in paint order. `SceneBuilder.addTexture` is a *scene-level* op; a texture **cannot** be drawn into a `ui.Picture` via `Canvas` (only already-imported static `ui.Image`s can; importing a live GPU surface to a `ui.Image` per frame defeats zero-copy). So `Texture` emits no `Painter`; it forces a picture-segment break and is composited as an `addTexture` op.

Goal: replace the monkey-patched `View.backgroundTextureId` / `backgroundTextureSize` / `View.repaint()` with a first-class scene-layer model.

##### Design decisions (agreed, with reasoning + rejected alternatives)

1. **Segmentation: split only at texture boundaries; texture-free subtrees cache to one `ui.Picture` (generalized `RepaintBoundary` caching); fast path = today's single picture, no perf hit for texture-free UIs.** Textures are leaves and force segment breaks among siblings; ancestors' pictures split into before/after segments around a nested texture. True z-order interleaving, multiple textures, textures inside transforms fall out for free.
2. **Scene coords: physical px** (walk multiplies offsets/sizes by `devicePixelRatio`), matching today's proven `canvas.scale(ratio)` + physical `addTexture`. *Rejected:* logical-px root `pushTransform(scale)` — uncertainty over whether `addTexture` respects an ancestor `pushTransform`.
3. **`isLayer`/`saveLayer` → `pushOpacity` / forced scene push.** `SceneBuilder.pushOpacity` is a composited opacity layer (no software rasterization, no implicit clip). Today's `Layer` uses canvas `saveLayer`, the expensive Skia op; we drop it. We lose `saveLayer`'s implicit clip-to-rect — `Layer` doesn't rely on it today (no `clipBehavior` prop). If clipping is ever needed, `pushClipRect` is the cheap composited equivalent.
4. **`TextureLayoutData = {final int textureId; final int frameId}`**, value equality on both. Physical size derived from `layout.size × devicePixelRatio` (rect/offset/transform come from the normal `Layout` fields). `textureId` is `int` on every dart:ui platform — confirmed via `flutter_wgpu`'s `WgpuTextureController` (IOSurface / D3D11 shared handle / pixel buffer / Android surface all register as `int` via MethodChannel, and `SceneBuilder.addTexture(int,...)` takes an int).
5. **`TextureSource = {int get textureId}`** — clean, unpolluted, no `frameAvailable`/`frameId`/`Listenable`. *Rejected:* `Listenable frameAvailable` — assumed an out-of-band external producer; wrong given the design bias that the producer is always a Reconciler. *Rejected:* `frameId` on `TextureSource` — pollutes a clean type and routes the value via a mutated-field side-channel read during render.
6. **`Texture` widget props = `(TextureSource source, int frame)`**; `frame` flows through Reactor's normal data flow (same-reconciler: parent `useState`; cross-reconciler: `Quote`/`Signal` of the frame value). `Texture` emits `Layout(data: TextureLayoutData(source.textureId, frame))`, no painter, no subscription. **The tuple `(textureId, frameId)` lives on the *output* `TextureLayoutData`; the *input* stays two clean pieces** — `TextureSource` answers identity, `frame` is the freshness counter.
7. **Zero-recompute/zero-repaint via the EXISTING layout bail, untouched.** `View.updateLayout`'s bypass stays pristine: `if (layout == _layout) return`. `Layout.==` already includes `data == other.data`, so a frameId bump ⇒ `TextureLayoutData` inequality ⇒ `Layout` inequality ⇒ composite; frameId unchanged ⇒ equality ⇒ bail ⇒ zero repaint. **Texture-content change is treated as the *same kind of event as a button recolor* — a value change in the layout descriptor — not a side-channel timing exception.** The dirty fiber triggers the reconcile that re-runs `measure` and propagates the new `Layout` up through `Gather`/`Yeet` to `LayoutSystem.then` → `updateLayout`, exactly the existing color-change code path. *Rejected:* modifying the bypass with a `containsTexture` branch ("composite every frame when a texture is present") — violated zero-repaint; a static GPU scene + idle producer would still composite. *Rejected:* a separate `view.composite()` public API + `CompositeSystem` for texture-content refresh — unnecessary once frameId makes the content change a normal value change.
8. **How the consumer learns "content changed" is dirty-fiber-driven, never per-frame.** Two reconciler topologies:
   - **Same-Reconciler** (producer's `useFrame` runs in the same reconcile as reactor_ui): the producer bumps `frame` via `useState`/props; the same reconcile re-runs `Texture`'s `measure` ⇒ new `Layout` ⇒ composite. No Portal needed. Confirmed by tracing `useFrame` (`ui/lib/src/system/animation/driver.dart`): it runs the callback AND `fiber.markAsDirty()` — the dirty signal is free; the only gap was that the *value* didn't change (hence frameId).
   - **Cross-Reconciler** (producer is a different `reconcile()` instance, possibly same Host): the producer cannot directly dirty the consumer's Reconciler. Use reactor-core's **Portal/Quote/Unquote/Signal** (`core/lib/src/portals.dart`): producer renders `Signal(portal)` (or a `useSignal` hook) per produced frame ⇒ marks the consumer's `Unquote` exit root dirty ⇒ consumer reconciles ⇒ `Texture` re-reads the frame value (carried by the same portal as the dirty signal, or via shared state). Timing is zero-latency when the producer renders in `useFrame` (begin-frame N) and the consumer composites in draw-frame N. **Contract:** producers render in `useFrame` (begin-frame), NOT in `useEffect` (post-reconcile) — else the consumer composites before the producer's frame is ready. `onNeedUpdate` on the producer's Reconciler (`core/lib/src/reconciler.dart`) is a coarse usable signal but fires on any producer dirty, not specifically post-render; precise version is an explicit `Signal` from inside the `useFrame` callback after `renderGpuFrame`.
9. **`Signal`/Portal cross-reconciler wiring and `CompositeSystem` are Phase 2.8**, not Phase 2.7. Phase 2.7 delivers the reactor_ui primitives and is tested by bumping `frame` directly in a test harness (mock producer), asserting the scene-walk emits `addTexture` and that equal-frame ⇒ no composite (bail).
10. **Web note:** `SceneBuilder.addTexture` is a **no-op on Flutter Web** (no external-texture bridge in the WebGL/skwasm engine). The web path is `dart:ui_web`'s `createImageFromTextureSource(htmlElement)` → `ui.Image` → `Canvas.drawImage` (a `ui.Image` drawn into the picture, NOT a scene layer). This is a genuinely different composite path and needs conditional imports. **Decision for Phase 2.7:** implement the native `addTexture` scene-walk path (non-web dart:ui platforms); stub the web conditional to throw `UnimplementedError` (+ TODO) until the `dart:ui_web` image path is picked up as its own sub-phase. So Phase 2.7 has *one* platform split — web vs everything-else — scoped to the `Texture` widget's composite emission. The `TextureLayoutData`/`TextureSource`/`Texture` interface is identical; only the composite emission differs. (Refines the original Phase 2.8 entry's per-platform conditional claim — see Phase 2.8 update below.)

##### Implementation plan (Phase 2.7, reactor_ui only — no wgpu dep)

- **`TextureLayoutData extends LayoutData`** with `{final int textureId; final int frameId}` + value equality.
- **`TextureSource`** abstract: `int get textureId`.
- **`Texture` widget** (StatelessWidget): props `(TextureSource source, int frame)`; `build` returns `Render` with `measure` that emits `Layout(size: constraints.biggest, data: TextureLayoutData(source.textureId, frame))` — no painter. Conditional composite emission: native → scene `addTexture` layer; web → throw `UnimplementedError` (+ TODO) until the `dart:ui_web` sub-phase.
- **Scene-walk in `View.updateLayout`**: replace `paintNode`-into-one-picture + `renderPicture` with a `SceneBuilder` walk. Emit `addPicture(offset, cachedPictureSegment)` for contiguous picture segments, `addTexture(textureId, offset, w, h)` for texture nodes, `pushTransform`/`pushOpacity` for transform/layer/opacity. Reuse cached pictures (generalized `RepaintBoundary`); no re-record on equal layout. Keep the existing `if (layout == _layout) return` bail untouched.
- **Extract a pure "scene plan" data structure** (segment list: `pictureSegment(pic, offset) | textureLayer(id, frame, rect) | pushTransform(...) | pushOpacity(...)`) that is fully unit-testable, plus a thin renderer that applies the plan to a real `ui.SceneBuilder`. Tests assert the plan; the renderer is trivial glue.
- **Delete** `View.backgroundTextureId`, `View.backgroundTextureSize`, `View.repaint()` and the bypass's texture early-return hack.
- **Tests:** `MockTextureSource` (fixed textureId, no GPU) + a test harness that bumps `frame` to simulate producer frames. Assert: (a) scene-walk emits `addTexture` at the correct rect/offset/transform; (b) equal-frame ⇒ no composite (bail); (c) frameId bump ⇒ composite; (d) texture-free UI ⇒ fast path, single cached picture, no perf hit.

##### Files (planned, reactor_ui)
- `ui/lib/src/builtins.dart` — `TextureLayoutData`.
- `ui/lib/src/services/texture_source.dart` (new) — `TextureSource` interface.
- `ui/lib/src/widgets/texture.dart` (new) — `Texture` widget (+ conditional composite emission stub for web).
- `ui/lib/src/services/view.dart` — scene-walk rewrite, delete monkey-patch fields, retain bail.
- `ui/test/texture_scene_test.dart` (new) — scene-plan unit tests with `MockTextureSource`.

#### Phase 2.8: `reactor_ui_wgpu` Adapter — `GpuViewport` (DEFERRED — native-only; refined 2026-06-20)

Refined after Phase 2.9. The native-w/HUD mode's `GpuCanvas` widget (currently local to `example/basic/lib/gpu_canvas.dart`) is the seed of this adapter. Phase 2.8 now means: extract `GpuCanvas` + `WgpuTextureSource` + `GpuFrameRunner` into a thin `reactor_ui_wgpu` package (depends on reactor_ui + reactor_wgpu + flutter_wgpu; reactor_wgpu stays UI-free), renamed/exposed as `GpuViewport`. **Native-only** — web never uses it (web is reactor_dom/DOM-canvas, no `addTexture`, no `TextureSource`). Captured here so a future session can pick it up.

- New thin adapter package `reactor_ui_wgpu` (depends on reactor_ui +
  reactor_wgpu + flutter_wgpu). reactor_wgpu stays standalone / UI-free.
- One user-facing widget `GpuViewport` with **a single non-conditional dart:ui
  impl over `TextureSurfaceTarget` + `Texture`** for all *non-web* dart:ui
  platforms (ios/macos/windows/linux/android). Zero-copy via
  `Scene.addTexture`. (Refined from an earlier per-platform conditional claim —
  under the agreed dart:ui-only scope, `addTexture` works uniformly on all
  non-web platforms; web is the only divergence — see Web sub-phase below.)
- `GpuViewport` shape (Sketch): `Unquote(portal: gpuPortal)` whose exit
  children are the GPU draw tree; the GPU draw tree `Quote`s into `gpuPortal`
  from wherever it lives — same Reconciler or a different one. This is the
  Portal/`Signal` cross-reconciler wiring (Phase 2.7 decision 8) applied to the
  harmonization: one Portal, the `Texture` widget reads `(textureId, frame)`
  from the quoted state.
- `WgpuTextureSource implements TextureSource` — adapts
  `WgpuTextureController` (`int get textureId => controller.textureId ?? 0`).
  This is the seam between reactor_ui (GPU-agnostic) and the GPU backend.
- `frame` propagation: **same-reconciler** — `GpuViewport` holds `useState(frame)`;
  the GPU render loop (`useFrame`) bumps it after each `renderGpuFrame`. **cross-reconciler** — `Signal(portal)` after each render ⇒ consumer's `Unquote` exit
  root dirties ⇒ consumer reconciles ⇒ `Texture` re-reads the frame value carried
  by the portal. **Contract:** producers render in `useFrame` (begin-frame), not
  `useEffect` (post-reconcile).
- `GpuSurface` becomes layout-driven (reads layout rect × dpr → physical px,
  resizes target on layout change). Core `GpuSurfaceTarget.configure` already
  supports in-place resize; only the caller changes.
- Migrate `example/basic` to `GpuViewport`, replacing the **interim** Phase 2.7/2.8-web wiring (the local `WgpuTextureSource`/`WebTextureSource` + manual `Stack`/`useFrame`/`setFrame(frame+1)` in the shared `GpuRenderer` + the conditional `PlatformGpuSurfaceController`) with the single `GpuViewport` widget. `WgpuTextureSource`/`WebTextureSource` move here from the example into `reactor_ui_wgpu` as the reactor_ui↔backend seams; the conditional `PlatformGpuSurfaceController` + the `textureId` analyzability shim are deleted in favor of `GpuViewport`'s unified per-platform internals. *(If the "Web zero-copy course correction" revert lands first, the `WebTextureSource`/`PlatformGpuSurfaceController` go away with the revert — this bullet then only migrates the native `WgpuTextureSource` path; revisit scope then.)*
- Naturally supports **multiple GPU viewports** (each `Texture` is its own
  scene layer) — the old single-`backgroundTextureId` could not.
- **Hit-testing / input on GPU content** deferred: a `Texture` is non-interactive
  (texture content doesn't receive pointers). For interactive 3D, the viewport
  can later host a transparent gesture-detector overlay forwarding events to
  the GPU app. Revisit later.

##### Web sub-phase (✅ IMPLEMENTED 2026-06-19 — see "Iterations So Far" above, the "Phase 2.8 Web sub-phase" entry, for the full decisions, final file layout, and the conditional-`TextureSource`/analyzability-shim reasoning)

> ⚠ **COURSE-CORRECTION PENDING (2026-06-19)** — see the "Web zero-copy course correction" roadmap item under "Iterations To Do". The `createImageFromTextureSource` path implemented here is a **per-frame GPU copy** (not zero-copy), misaligning with the project's zero-copy-compositor goal; a decision to revert (restore reactor_dom/DOM-canvas) is pending. The details below remain accurate as a record of what's currently in the tree.

- Flutter Web's `SceneBuilder.addTexture` is a no-op. The web path uses
  `dart:ui_web`'s `createImageFromTextureSource(htmlElement)` → `ui.Image` →
  `Canvas.drawImage` (a `ui.Image` drawn into the picture, not a scene layer) —
  a genuinely different composite path, implemented as a **conditional export**
  of the `Texture`/`TextureSource` impl (native → `addTexture` scene layer; web →
  `createImageFromTextureSource` image path). The public names are identical; the
  `TextureSource` *shape* differs (native `int textureId` vs web
  `HTMLCanvasElement`).
- Web `TextureSource` wraps an off-DOM `HTMLCanvasElement` (NOT reactor_dom's
  `DomElement('canvas')`) — a pure-dart:ui web path was chosen over reactor_dom;
  `main_web.dart`/reactor_dom are deleted and the example is unified to one
  `main.dart` using `render()` on both platforms.
- The web `Texture` is **stateful** (async image cache via
  `createImageFromTextureSource`, which is async on canvas-kit under the safe
  `transferOwnership: false`) with a ~1-frame latency and a generation guard;
  see the Iterations-So-Far entry for details.
- **Remaining:** web `Texture` widget unit test (needs `flutter test --platform
  chrome` infra); dynamic-content timing (WebGPU `queue.submit` is async —
  invisible for the solid-clear example); `transferOwnership: true` sync
  optimization (ownership semantics on a reused canvas are undocumented).

#### Later: Pure-Canvas / Pure-Native (no dart:ui) reactor_wgpu targets (DEFERRED)

Out of scope for the current dart:ui-only effort. Captured so a future session
has the entry point.

- **Pure-canvas (reactor_dom, browser):** ✅ (2026-06-20) The web target is now this — `main_web.dart` renders the GPU viewport as a DOM `<canvas>` positioned by reactor_dom, browser-composited, no `ui.Scene`/`addTexture`. See Phase 2.9. (Finer z-order interleaving on web would still need the deferred Method 2 custom WebGPU compositor.)
- **Pure-native (no dart:ui, no Flutter):** headless/server/embedded GPU rendering where there is no `ui.FlutterView` to `render(scene)` into. reactor_wgpu renders to a `NativeSurfaceTarget` (FFI swapchain bound to a window handle) or an off-screen texture, with no reactor_ui `View`/background API at all. The `reactor_wgpu` core already supports this (`sealed GpuSurfaceTarget` + `GpuSurface`); `NativeSurfaceTarget.present` is the OS swap. **Only the example wiring remains** — a `main_native.dart` (no `dart:ui`, no Flutter) that constructs a `NativeSurfaceTarget` from a window handle and mounts `GpuSurface` directly. This is the deferred "native, no HUD" mode example (Phase 2.9 mode 2).
- Both are independent of Phase 2.7/2.8 and can be pursued in any order once the
  dart:ui path lands.

#### Phase 3: Shaders and Pipelines
- Create `<GPUShader>` component to define shader sources (WGSL).
- Create `<GPURenderPipeline>` to wrap render pipeline creation (vertex state, fragment state, primitives).
- Support automatic pipeline recreation if shader/configuration props change.

#### Phase 4: Buffers & Bind Groups
- Create `<GPUBuffer>` component to allocate and write memory to the GPU.
- Create `<GPUBindGroup>` component to group buffers/samplers/textures and map them to pipeline bindings.

#### Phase 5: Frame Reconciliation & Submission
- Design a frame command encoder system that collects draw commands from children.
- Submit the command buffer on every frame (using requestAnimationFrame or ticker).

#### Phase 6: Shader Closures & Composed Pipelines
- Implement a shader compiler/linker capable of composing modular shader functions at runtime.
- Support "Shader Closures" binding code to CPU-managed buffers and data sources.
- Link transforms, lighting models, and material functions into a single compiled shader module.

#### Phase 7: Reactive Scene Graph & Matrix Concat
- Create `<Node>` components that concatenate and forward transform matrices via context.
- Support non-matrix spatial transforms (e.g., coordinate warping functions) linked directly into vertex shaders.
- Integrate covariant/contravariant differential transformations for tangents and normals.

#### Phase 8: Instancing & Reverse Context Captures
- Create an `<Instances>` wrapper component that receives a list of transforms from child components.
- Implement a tree-reduction or "capture" mechanism that runs after child components evaluate to collect instance data.
- Pack collected transforms dynamically into a GPU buffer for a single instanced draw call.

#### Phase 9: Swappable Renderers & Virtual Passes
- Implement a logical render pass component (`<Pass>`) and bucket grouping (opaque, transparent, shadow, picking).
- Build swappable high-level renderers (e.g., `<ForwardRenderer>`, `<DeferredRenderer>`) that interpret logical passes and translate them to GPU commands.

#### Phase 10: Compute Abstractions (Data, Stage, Kernel)
- Create `<ComputeData>` component to statefully allocate GPU buffers and handle history/double-buffering.
- Create `<Stage>` to define compute rendering targets.
- Create `<Kernel>` to run compute dispatches, auto-parsing workgroup sizes from WGSL source files.
