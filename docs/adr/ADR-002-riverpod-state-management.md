# ADR-002: Riverpod for App State and Dependencies

## Status

Accepted

## Date

2026-10-28

## Context

The Flutter app reads local study data and preferences across several screens. Tests also need to provide in-memory databases and substitute repositories.

## Decision

Use `flutter_riverpod` 3.5.0 for app state and dependency providers. The root provider scope is set up in the app entry point, and the providers are defined in `lib/features/providers.dart`. Screens read or watch providers and use repository interfaces for data operations.

## Consequences

Providers make dependencies available to the screens and can be overridden in tests. Developers need to understand provider lifecycle and the difference between watching, reading, and listening to state. See [ARCHITECTURE.md](../ARCHITECTURE.md) for the current app structure.

## Alternatives considered

The project selected Riverpod because it fits the current Flutter app and test setup. Other state-management approaches were considered in the project planning; this record does not claim they are unsuitable for other applications.
