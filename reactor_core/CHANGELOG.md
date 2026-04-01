# Changelog

All notable changes to this project will be documented in this file.

## [1.0.0] - 2025-12-21

- Enforce component immutability using `package:meta`.
- Define core `Component` type.
- Initial commit.

## [Unreleased]

## [1.0.1] - 2026-04-01

- Created `StatelessWidget` and `StatefulWidget` abstractions.
- Fixed a reconciler bug where hooks lost their fiber references during `_cloneFiberList` bailout.
- Added public hooks API: `useState`, `useEffect` and `useContext`.
- Added `ContextProvider` component for dependency injection.
- Implemented hooks infrastructure in `reconciler.dart`.
- Refactored commit phase to handle non-DOM effects.
