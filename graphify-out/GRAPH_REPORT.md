# Graph Report - .  (2026-04-30)

## Corpus Check
- Corpus is ~27,988 words - fits in a single context window. You may not need a graph.

## Summary
- 312 nodes · 279 edges · 67 communities detected
- Extraction: 96% EXTRACTED · 4% INFERRED · 0% AMBIGUOUS · INFERRED: 10 edges (avg confidence: 0.88)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- [[_COMMUNITY_Reactor DOM Core & Examples|Reactor DOM Core & Examples]]
- [[_COMMUNITY_TodoApp Example & Benchmarks|TodoApp Example & Benchmarks]]
- [[_COMMUNITY_Built-in Components & Widgets|Built-in Components & Widgets]]
- [[_COMMUNITY_Fiber & Hook System Internals|Fiber & Hook System Internals]]
- [[_COMMUNITY_Reconciler Implementation|Reconciler Implementation]]
- [[_COMMUNITY_Component & Reconciler Unit Tests|Component & Reconciler Unit Tests]]
- [[_COMMUNITY_Core Architectural Design|Core Architectural Design]]
- [[_COMMUNITY_Context System Tests|Context System Tests]]
- [[_COMMUNITY_Capture & Spatial Routing Tests|Capture & Spatial Routing Tests]]
- [[_COMMUNITY_Terminal Interface Example|Terminal Interface Example]]
- [[_COMMUNITY_Classical Widget Tests|Classical Widget Tests]]
- [[_COMMUNITY_DOM Primitive Examples|DOM Primitive Examples]]
- [[_COMMUNITY_Hook Edge Case Tests|Hook Edge Case Tests]]
- [[_COMMUNITY_Generic Component Example|Generic Component Example]]
- [[_COMMUNITY_Experimental Fiber Reconcilers|Experimental Fiber Reconcilers]]
- [[_COMMUNITY_Component Base Classes|Component Base Classes]]
- [[_COMMUNITY_Dependency Tracking & Optimization|Dependency Tracking & Optimization]]
- [[_COMMUNITY_TodoApp State Management|TodoApp State Management]]
- [[_COMMUNITY_Resource Management|Resource Management]]
- [[_COMMUNITY_Gather Boundary|Gather Boundary]]
- [[_COMMUNITY_Fiber Lifecycle|Fiber Lifecycle]]
- [[_COMMUNITY_Component Protocol|Component Protocol]]
- [[_COMMUNITY_Upstream Data Flow|Upstream Data Flow]]
- [[_COMMUNITY_Context State Management|Context State Management]]
- [[_COMMUNITY_Memoization & Boundaries|Memoization & Boundaries]]
- [[_COMMUNITY_Community 26|Community 26]]
- [[_COMMUNITY_Community 27|Community 27]]
- [[_COMMUNITY_Community 28|Community 28]]
- [[_COMMUNITY_Community 29|Community 29]]
- [[_COMMUNITY_Community 30|Community 30]]
- [[_COMMUNITY_Community 31|Community 31]]
- [[_COMMUNITY_Community 32|Community 32]]
- [[_COMMUNITY_Community 33|Community 33]]
- [[_COMMUNITY_Community 34|Community 34]]
- [[_COMMUNITY_Community 35|Community 35]]
- [[_COMMUNITY_Community 36|Community 36]]
- [[_COMMUNITY_Community 37|Community 37]]
- [[_COMMUNITY_Community 38|Community 38]]
- [[_COMMUNITY_Community 39|Community 39]]
- [[_COMMUNITY_Community 40|Community 40]]
- [[_COMMUNITY_Community 41|Community 41]]
- [[_COMMUNITY_Community 42|Community 42]]
- [[_COMMUNITY_Community 43|Community 43]]
- [[_COMMUNITY_Community 44|Community 44]]
- [[_COMMUNITY_Community 45|Community 45]]
- [[_COMMUNITY_Community 46|Community 46]]
- [[_COMMUNITY_Community 47|Community 47]]
- [[_COMMUNITY_Community 48|Community 48]]
- [[_COMMUNITY_Community 49|Community 49]]
- [[_COMMUNITY_Community 50|Community 50]]
- [[_COMMUNITY_Community 51|Community 51]]
- [[_COMMUNITY_Community 52|Community 52]]
- [[_COMMUNITY_Community 53|Community 53]]
- [[_COMMUNITY_Community 54|Community 54]]
- [[_COMMUNITY_Community 55|Community 55]]
- [[_COMMUNITY_Community 56|Community 56]]
- [[_COMMUNITY_Community 57|Community 57]]
- [[_COMMUNITY_Community 58|Community 58]]
- [[_COMMUNITY_Community 59|Community 59]]
- [[_COMMUNITY_Community 60|Community 60]]
- [[_COMMUNITY_Community 61|Community 61]]
- [[_COMMUNITY_Community 62|Community 62]]
- [[_COMMUNITY_Community 63|Community 63]]
- [[_COMMUNITY_Community 64|Community 64]]
- [[_COMMUNITY_Community 65|Community 65]]
- [[_COMMUNITY_Community 66|Community 66]]
- [[_COMMUNITY_Community 67|Community 67]]

## God Nodes (most connected - your core abstractions)
1. `package:reactor_core/reactor_core.dart` - 19 edges
2. `package:test/test.dart` - 8 edges
3. `Fiber` - 7 edges
4. `DomElement` - 6 edges
5. `package:web/web.dart` - 5 edges
6. `Reconciler` - 5 edges
7. `component.dart` - 4 edges
8. `StatefulWidget` - 4 edges
9. `package:dart_console/dart_console.dart` - 3 edges
10. `hooks.dart` - 3 edges

## Surprising Connections (you probably didn't know these)
- `Flat Array Hooks` --rationale_for--> `Fiber`  [INFERRED]
  core/docs/use-gpu-reconciler.md → core/lib/src/fiber.dart
- `Three-Way Handshake` --rationale_for--> `Fiber`  [INFERRED]
  core/docs/react-ui-layout.md → core/lib/src/fiber.dart
- `Reactor Architecture` --rationale_for--> `FiberContext`  [INFERRED]
  core/docs/reactor-design.md → core/lib/src/fiber.dart
- `Yeet/Gather Reduction` --rationale_for--> `YeetState`  [INFERRED]
  core/docs/use-gpu-reconciler.md → core/lib/src/fiber.dart
- `No-Hooks` --rationale_for--> `useState`  [INFERRED]
  core/docs/no-op-hooks.md → core/lib/src/hooks.dart

## Hyperedges (group relationships)
- **Spatial Reduction Pattern** — builtins_gather, builtins_yeet, builtins_resume, builtins_capture [INFERRED 0.95]
- **Hooks API** — reconciler_usestate, reconciler_useeffect, reconciler_usecontext, reconciler_useref, reconciler_useresource [INFERRED 0.95]
- **Class Lifecycle on Hooks** — widgets_statefulwidget, widgets_state [INFERRED 0.90]
- **Hooks API** — hooks_usestate, hooks_useeffect, hooks_usecontext, hooks_useref, hooks_useresource, hooks_usecapture, hooks_usefiber [EXTRACTED 1.00]
- **Reactor DOM Components** — widgets_div, widgets_button, element_domelement, context_domparentcontext [EXTRACTED 1.00]
- **Spatial Data Flow Patterns** — fiber_yeetstate, hooks_usecapture [INFERRED 0.80]
- **Upstream Data Flow Mechanisms** — use_gpu_hooks_yeet, use_gpu_hooks_gather, use_gpu_hooks_usecapture, use_gpu_hooks_capture [INFERRED 0.90]
- **Core Component Hooks** — use_gpu_hooks_usestate, use_gpu_hooks_usememo, use_gpu_hooks_usecallback, use_gpu_hooks_useref, use_context_usecontext, use_effect_useeffect [INFERRED 0.95]

## Communities

### Community 0 - "Reactor DOM Core & Examples"
Cohesion: 0.08
Nodes (22): context.dart, dart:js_interop, element.dart, package:reactor_core/reactor_core.dart, package:reactor_dom/reactor_dom.dart, package:web/web.dart, src/context.dart, renderFn (+14 more)

### Community 1 - "TodoApp Example & Benchmarks"
Cohesion: 0.08
Nodes (22): app.dart, dart:convert, package:dart_console/dart_console.dart, package:reactor_core/src/reconciler.dart, terminal.dart, App, handleInput, Tasks (+14 more)

### Community 2 - "Built-in Components & Widgets"
Cohesion: 0.09
Nodes (22): component.dart, hooks.dart, Capture, Context, ContextProvider, Gather, MapReducer, Provider (+14 more)

### Community 3 - "Fiber & Hook System Internals"
Cohesion: 0.09
Nodes (22): builtins.dart, package:fast_immutable_collections/fast_immutable_collections.dart, package:reactor_core/src/fiber.dart, reconciler.dart, compareTo, compute, dispose, Fiber (+14 more)

### Community 4 - "Reconciler Implementation"
Cohesion: 0.09
Nodes (21): dart:collection, fiber.dart, _areDependenciesEqual, _buildContinuation, defaultUpdateCallback, Exception, Function, _generateId (+13 more)

### Community 5 - "Component & Reconciler Unit Tests"
Cohesion: 0.1
Nodes (17): package:test/test.dart, Leaf, main, MultipleChildren, OneChild, Counter, Function, main (+9 more)

### Community 6 - "Core Architectural Design"
Cohesion: 0.12
Nodes (17): Fiber, FiberContext, HookState, IFiber, YeetState, Three-Way Handshake, Reactor Architecture, Reconciler.current (+9 more)

### Community 7 - "Context System Tests"
Cohesion: 0.18
Nodes (10): Consumer, ContextProvider, Function, main, MultiConsumer, OptimizedConsumer, OptimizedIntermediate, OptimizedRoot (+2 more)

### Community 8 - "Capture & Spatial Routing Tests"
Cohesion: 0.18
Nodes (10): App, BailedOutCaptureApp, DeepStateChild, Function, Item, Layout, main, NestedCaptureApp (+2 more)

### Community 9 - "Terminal Interface Example"
Cohesion: 0.18
Nodes (10): dart:async, dart:io, clear, dispose, moveCursor, resetStyle, runUntilQuit, setStyle (+2 more)

### Community 10 - "Classical Widget Tests"
Cohesion: 0.2
Nodes (9): App, CounterWidget, _CounterWidgetState, didUpdateWidget, dispose, Function, GreetingWidget, initState (+1 more)

### Community 11 - "DOM Primitive Examples"
Cohesion: 0.22
Nodes (10): domParentContext, DomElement, useContext, useEffect, useResource, useState, No-Hooks, CounterApp (+2 more)

### Community 12 - "Hook Edge Case Tests"
Cohesion: 0.22
Nodes (8): Breakage, Counter, EffectTest, Function, Leaf, main, ShiftingLoop, TrailingConditional

### Community 13 - "Generic Component Example"
Cohesion: 0.25
Nodes (7): App, build, Button, createState, main, Text, toString

### Community 14 - "Experimental Fiber Reconcilers"
Cohesion: 0.25
Nodes (8): Fiber Array Reconciler, Structural Stability, Effect Queue, Fiber Node, Reconciliation Engine, StatelessWidget, useState, HookState

### Community 15 - "Component Base Classes"
Cohesion: 0.29
Nodes (6): package:meta/meta.dart, build, Component, createState, toString, Widget

### Community 16 - "Dependency Tracking & Optimization"
Cohesion: 0.33
Nodes (6): Centralized Dependency Tracking, DomElement, useContext, useEffect, useContext, useResource

### Community 17 - "TodoApp State Management"
Cohesion: 0.67
Nodes (3): App, Tasks, TerminalContext

### Community 18 - "Resource Management"
Cohesion: 1.0
Nodes (2): Capture, useResource

### Community 19 - "Gather Boundary"
Cohesion: 1.0
Nodes (2): Gather, Resume

### Community 20 - "Fiber Lifecycle"
Cohesion: 1.0
Nodes (2): Yeet, useFiber

### Community 21 - "Component Protocol"
Cohesion: 1.0
Nodes (2): Component, Widget

### Community 22 - "Upstream Data Flow"
Cohesion: 1.0
Nodes (2): useCapture, yeet

### Community 23 - "Context State Management"
Cohesion: 1.0
Nodes (2): Copy-on-Write, FiberContext

### Community 24 - "Memoization & Boundaries"
Cohesion: 1.0
Nodes (2): Relayout Boundary, memo

### Community 26 - "Community 26"
Cohesion: 1.0
Nodes (1): StatelessWidget

### Community 27 - "Community 27"
Cohesion: 1.0
Nodes (1): Context

### Community 28 - "Community 28"
Cohesion: 1.0
Nodes (1): ContextProvider

### Community 29 - "Community 29"
Cohesion: 1.0
Nodes (1): Ref

### Community 30 - "Community 30"
Cohesion: 1.0
Nodes (1): useContext

### Community 31 - "Community 31"
Cohesion: 1.0
Nodes (1): Terminal

### Community 32 - "Community 32"
Cohesion: 1.0
Nodes (1): useRef

### Community 33 - "Community 33"
Cohesion: 1.0
Nodes (1): useLatestRef

### Community 34 - "Community 34"
Cohesion: 1.0
Nodes (1): useCapture

### Community 35 - "Community 35"
Cohesion: 1.0
Nodes (1): useFiber

### Community 36 - "Community 36"
Cohesion: 1.0
Nodes (1): useHook

### Community 37 - "Community 37"
Cohesion: 1.0
Nodes (1): useProvider

### Community 38 - "Community 38"
Cohesion: 1.0
Nodes (1): renderDom

### Community 39 - "Community 39"
Cohesion: 1.0
Nodes (1): build method

### Community 40 - "Community 40"
Cohesion: 1.0
Nodes (1): HookWidget

### Community 41 - "Community 41"
Cohesion: 1.0
Nodes (1): useMemo

### Community 42 - "Community 42"
Cohesion: 1.0
Nodes (1): useOne

### Community 43 - "Community 43"
Cohesion: 1.0
Nodes (1): useCallback

### Community 44 - "Community 44"
Cohesion: 1.0
Nodes (1): useRef

### Community 45 - "Community 45"
Cohesion: 1.0
Nodes (1): useAwait

### Community 46 - "Community 46"
Cohesion: 1.0
Nodes (1): useHooks

### Community 47 - "Community 47"
Cohesion: 1.0
Nodes (1): useVersion

### Community 48 - "Community 48"
Cohesion: 1.0
Nodes (1): useDouble

### Community 49 - "Community 49"
Cohesion: 1.0
Nodes (1): useLog

### Community 50 - "Community 50"
Cohesion: 1.0
Nodes (1): memoArgs

### Community 51 - "Community 51"
Cohesion: 1.0
Nodes (1): gather

### Community 52 - "Community 52"
Cohesion: 1.0
Nodes (1): multiGather

### Community 53 - "Community 53"
Cohesion: 1.0
Nodes (1): mapReduce

### Community 54 - "Community 54"
Cohesion: 1.0
Nodes (1): fence

### Community 55 - "Community 55"
Cohesion: 1.0
Nodes (1): quoteTo

### Community 56 - "Community 56"
Cohesion: 1.0
Nodes (1): provide

### Community 57 - "Community 57"
Cohesion: 1.0
Nodes (1): capture

### Community 58 - "Community 58"
Cohesion: 1.0
Nodes (1): domParentContext

### Community 59 - "Community 59"
Cohesion: 1.0
Nodes (1): Topological Ordering

### Community 60 - "Community 60"
Cohesion: 1.0
Nodes (1): Bailout Strategy

### Community 61 - "Community 61"
Cohesion: 1.0
Nodes (1): Spatial Reductions

### Community 62 - "Community 62"
Cohesion: 1.0
Nodes (1): makeDependencyTracker

### Community 63 - "Community 63"
Cohesion: 1.0
Nodes (1): Layout Thunks

### Community 64 - "Community 64"
Cohesion: 1.0
Nodes (1): useState

### Community 65 - "Community 65"
Cohesion: 1.0
Nodes (1): Effect Tags

### Community 66 - "Community 66"
Cohesion: 1.0
Nodes (1): FiberContext

### Community 67 - "Community 67"
Cohesion: 1.0
Nodes (1): Double-Buffered Array

## Knowledge Gaps
- **251 isolated node(s):** `OneChild`, `MultipleChildren`, `Leaf`, `main`, `Leaf` (+246 more)
  These have ≤1 connection - possible missing edges or undocumented components.
- **Thin community `Resource Management`** (2 nodes): `Capture`, `useResource`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Gather Boundary`** (2 nodes): `Gather`, `Resume`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Fiber Lifecycle`** (2 nodes): `Yeet`, `useFiber`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Component Protocol`** (2 nodes): `Component`, `Widget`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Upstream Data Flow`** (2 nodes): `useCapture`, `yeet`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Context State Management`** (2 nodes): `Copy-on-Write`, `FiberContext`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Memoization & Boundaries`** (2 nodes): `Relayout Boundary`, `memo`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 26`** (1 nodes): `StatelessWidget`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 27`** (1 nodes): `Context`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 28`** (1 nodes): `ContextProvider`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 29`** (1 nodes): `Ref`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 30`** (1 nodes): `useContext`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 31`** (1 nodes): `Terminal`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 32`** (1 nodes): `useRef`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 33`** (1 nodes): `useLatestRef`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 34`** (1 nodes): `useCapture`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 35`** (1 nodes): `useFiber`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 36`** (1 nodes): `useHook`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 37`** (1 nodes): `useProvider`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 38`** (1 nodes): `renderDom`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 39`** (1 nodes): `build method`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 40`** (1 nodes): `HookWidget`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 41`** (1 nodes): `useMemo`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 42`** (1 nodes): `useOne`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 43`** (1 nodes): `useCallback`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 44`** (1 nodes): `useRef`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 45`** (1 nodes): `useAwait`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 46`** (1 nodes): `useHooks`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 47`** (1 nodes): `useVersion`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 48`** (1 nodes): `useDouble`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 49`** (1 nodes): `useLog`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 50`** (1 nodes): `memoArgs`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 51`** (1 nodes): `gather`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 52`** (1 nodes): `multiGather`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 53`** (1 nodes): `mapReduce`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 54`** (1 nodes): `fence`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 55`** (1 nodes): `quoteTo`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 56`** (1 nodes): `provide`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 57`** (1 nodes): `capture`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 58`** (1 nodes): `domParentContext`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 59`** (1 nodes): `Topological Ordering`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 60`** (1 nodes): `Bailout Strategy`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 61`** (1 nodes): `Spatial Reductions`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 62`** (1 nodes): `makeDependencyTracker`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 63`** (1 nodes): `Layout Thunks`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 64`** (1 nodes): `useState`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 65`** (1 nodes): `Effect Tags`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 66`** (1 nodes): `FiberContext`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.
- **Thin community `Community 67`** (1 nodes): `Double-Buffered Array`
  Too small to be a meaningful cluster - may be noise or needs more connections extracted.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `package:reactor_core/reactor_core.dart` connect `Reactor DOM Core & Examples` to `TodoApp Example & Benchmarks`, `Component & Reconciler Unit Tests`, `Context System Tests`, `Capture & Spatial Routing Tests`, `Terminal Interface Example`, `Classical Widget Tests`, `Hook Edge Case Tests`, `Generic Component Example`?**
  _High betweenness centrality (0.146) - this node is a cross-community bridge._
- **Why does `component.dart` connect `Built-in Components & Widgets` to `Fiber & Hook System Internals`, `Reconciler Implementation`?**
  _High betweenness centrality (0.026) - this node is a cross-community bridge._
- **Why does `package:test/test.dart` connect `Component & Reconciler Unit Tests` to `Capture & Spatial Routing Tests`, `Classical Widget Tests`, `Hook Edge Case Tests`, `Context System Tests`?**
  _High betweenness centrality (0.016) - this node is a cross-community bridge._
- **Are the 3 inferred relationships involving `Fiber` (e.g. with `Reconciler` and `Flat Array Hooks`) actually correct?**
  _`Fiber` has 3 INFERRED edges - model-reasoned connections that need verification._
- **What connects `OneChild`, `MultipleChildren`, `Leaf` to the rest of the system?**
  _251 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Reactor DOM Core & Examples` be split into smaller, more focused modules?**
  _Cohesion score 0.08 - nodes in this community are weakly interconnected._
- **Should `TodoApp Example & Benchmarks` be split into smaller, more focused modules?**
  _Cohesion score 0.08 - nodes in this community are weakly interconnected._