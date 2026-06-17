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
   - **Reactor Mapping**: A `<GPUSurface>` or `<GPUCanvas>` component that configures the target texture format and size, and provides context for render passes.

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
- `[x]` Phase 2: Canvas Presentation Surface (Implemented `<GPUSurface>`, `GpuSurfaceContext`, `GpuSurfaceManager`, and platform conditional setups).
  * **Architectural Decisions & Reasoning**:
    1. **Unified Abstraction (`GPUSurface`)**: Selected `GPUSurface` rather than `GPUCanvas` to align with platform-agnostic graphics nomenclature and avoid HTML5-centric naming bias.
    2. **Directory Cleanliness**: Renamed subfolder from `canvas/` to `surface/` to match unified naming.
    3. **Platform-Agnostic Compilation**: Isolated native FFI calls (`package:wgpu/wgpu_ffi.dart`) and web JS interop calls (`package:gpuweb_js/gpuweb_js.dart`) strictly within conditionally-loaded manager files.
    4. **Type-Safe Targets (`GpuSurfaceTarget`)**: Rejected generic `Object?` targets in favor of a sealed class hierarchy (`NativeSurfaceTarget`, `WebSurfaceTarget`, `MockSurfaceTarget`). Handled Dart VM runtime test safety by keeping `WebSurfaceTarget.canvas` as an `Object` reference in shared code, casting only inside web-only managers.
    5. **On-Demand Resource Allocation**: Optimized depth/stencil buffer allocations so that if `depthStencilFormat` is omitted (`null`), no GPU texture resources are allocated.

### Iterations To Do (Roadmap)

#### Phase 2.5: Multiplatform Example App with HUD Overlay
- Build a demo app compiled for both Web and macOS (native).
- Evolve the display progressively:
  - Phase 2 checkpoint: Solid background color clearance.
  - Phase 5 checkpoint: Rotating color-cycling triangle.
  - Later checkpoints: Shaded meshes, instance particles, etc.
- Implement a floating overlay HUD for runtime parameter tuning:
  - Built using browser DOM/HTML on Web targets.
  - Built using `package:reactor_ui` on macOS (native) targets.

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
