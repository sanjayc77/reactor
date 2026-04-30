# Changelog

All notable changes to this project will be documented in this file.

## [1.0.0] - 2025-12-21

- Enforce component immutability using `package:meta`.
- Define core `Component` type.
- Initial commit.


## [1.0.1] - 2026-04-01

- Created `StatelessWidget` and `StatefulWidget` abstractions.
- Fixed a reconciler bug where hooks lost their fiber references during `_cloneFiberList` bailout.
- Added public hooks API: `useState`, `useEffect` and `useContext`.
- Added `ContextProvider` component for dependency injection.
- Implemented hooks infrastructure in `reconciler.dart`.
- Refactored commit phase to handle non-DOM effects.

## [1.0.2] - 2026-04-29

### Added
- Implemented **Synchronous Single-Pass Reconciliation** inspired by the "Live" architecture.
- Added **Topological Ordering** for updates via a depth-sorted priority queue to prevent redundant renders.
- Introduced **Value-Based Reconciliation** support via `Component.props` returning Dart Records.
- Added $O(1)$ sibling indexing for high-performance fiber comparisons in large trees.
- Unified spatial reductions (`Gather`, `Yeet`, `Capture`) with continuation-based `Resume` processing.

### Changed
- Replaced double-buffered fiber trees with high-performance in-place reconciliation.
- Optimized context propagation to $O(1)$ using stable shared Ref objects and direct dependency tracking.
- Removed deferred commit phase in favor of immediate resource management and effect queuing.

### Fixed
- Resolved a major performance regression in `Capture` boundaries, improving aggregation speed by over 30x.
- Fixed a scheduling bug where new fibers could be skipped during initial mount.

## [Unreleased]
