---
name: flutter-clean-architecture
description: >-
  Guides structuring, organizing, and refactoring Flutter apps using a layered
  Clean Architecture inspired by project (core, domain, data, presentation)
  with centralized constants, typed failures, structured logging, abstract
  repository contracts, separated local/remote datasources, and modular
  feature folders. Use whenever creating, cleaning, or refactoring Flutter
  mobile features or codebases.
---

# Flutter Clean Architecture Skill

Use this architecture whenever building, organizing, or refactoring a Flutter application so UI, business contracts, data access, and cross-cutting utilities remain cleanly decoupled, easy to test, and simple to navigate.

## 1. Layered Directory Layout (`lib/`)

```text
lib/
├── main.dart                         # Minimal bootstrap: init services & run App
├── app.dart                          # MaterialApp.router + Theme + Root listeners
├── core/                             # Cross-cutting infrastructure (zero feature coupling)
│   ├── animations/                   # Shared loaders & motion curves
│   ├── constants/                    # Private-constructor constant classes (._())
│   │   ├── api_constants.dart        # All backend endpoint paths & external URLs
│   │   ├── app_constants.dart        # Limits, durations, pagination, defaults
│   │   ├── route_names.dart          # All GoRouter / Navigator route paths
│   │   └── storage_keys.dart         # All SharedPreferences / secure storage keys
│   ├── errors/                       # Typed AppFailure hierarchy (Server, Local, Auth, Validation)
│   ├── extensions/                   # BuildContextX, StringX, DateTimeX helpers
│   ├── route/                        # Centralized GoRouter configuration using RouteNames
│   ├── services/                     # LogService, Notifications, Speech/Device services
│   ├── theme/                        # ThemeData, color palettes, typography tokens
│   └── widgets/                      # Reusable cross-feature UI widgets & dialogs
├── domain/                           # Pure Dart contracts & entities (no Flutter UI / HTTP)
│   ├── entities/                     # Immutable domain entities & enums
│   └── repositories/                 # Abstract repository interfaces (contracts)
├── data/                             # Concrete I/O, DTO parsing, DI wiring
│   ├── datasources/
│   │   ├── local/                    # SharedPreferences / local persistence datasources
│   │   └── remote/                   # Supabase / HTTP REST remote datasources
│   ├── models/                       # JSON serialization / fromJson & toJson mappers (when separate)
│   ├── providers/                    # Dependency Injection providers (Riverpod / GetIt)
│   └── repositories/                 # Concrete *_repository_impl.dart implementing domain contracts
└── presentation/
    └── features/
        └── <feature_name>/           # One folder per product feature
            ├── controller/           # Riverpod Notifier / BLoC / Controller + State
            ├── screen/               # Top-level screen widget (thin composition)
            └── widgets/              # Small, focused, single-purpose widgets (1 widget per file)
```

## 2. Strict Rules & Conventions

1. **Dependency Direction**:
   - `presentation` → depends on `domain` (entities, repository contracts) and `core`.
   - `data` → implements `domain/repositories` using `data/datasources/{local,remote}` and `core`.
   - `domain` → pure Dart only; NEVER imports Flutter widgets or HTTP/Supabase SDKs.
   - `core` → shared infrastructure only; NEVER imports `presentation` features.
2. **Centralized Constants (`core/constants/`)**:
   - Every constant class uses a private constructor (`ClassName._();`) so it cannot be instantiated.
   - No hardcoded route strings (`'/login'`), API paths (`'/api/feedback'`), or SharedPreferences keys (`'dd_theme'`) inside screens or datasources — always reference `RouteNames`, `ApiConstants`, `StorageKeys`, and `AppConstants`.
3. **One Responsibility Per File & Import Order**:
   - Keep widgets, datasources, and repositories focused — split large screens (>250–300 lines) by extracting private helper widgets into `presentation/features/<feature>/widgets/`.
   - Order imports strictly: `dart:*` → external `package:*` (alphabetical) → internal `package:<app_name>/*` (alphabetical).
4. **Typed Failures & Centralized Logging**:
   - Wrap remote/local I/O errors in typed `AppFailure` subclasses (`ServerFailure`, `LocalFailure`, `AuthFailure`, `ValidationFailure`) and log through `LogService.instance` (debug-formatted logs + global Flutter/Platform error hooks).
5. **Simplicity First (No Over-Engineering)**:
   - Adapt to the project's existing state manager (Riverpod, BLoC, etc.) — do NOT introduce redundant wrappers or unnecessary third-party libraries just for ceremony.
   - Only add dedicated `usecases/` classes when a business operation combines multiple repositories or complex domain rules; otherwise controllers may depend directly on abstract `domain/repositories` contracts.

## 3. Refactoring Checklist (Zero-Breakage Procedure)

When cleaning an existing Flutter app:

1. Create `core/constants/` (`route_names.dart`, `api_constants.dart`, `storage_keys.dart`, `app_constants.dart`), `core/errors/app_failure.dart`, `core/extensions/build_context_x.dart`, and `core/services/log_service.dart`.
2. Move/create pure entities in `domain/entities/` and abstract repository contracts in `domain/repositories/`.
3. Separate raw I/O into `data/datasources/local/` and `data/datasources/remote/`, implement `data/repositories/*_repository_impl.dart`, and wire DI cleanly in `data/providers/`.
4. Reorganize screens into `presentation/features/<feature>/{screen,widgets,controller}/`, replacing hardcoded route/API/storage strings with `core/constants/*` and removing any direct HTTP/Supabase calls from UI widgets.
5. Delete legacy/duplicate files after updating all imports.
6. Verify thoroughly:
   - `flutter analyze` → **0 issues**
   - `flutter test` (if tests exist) → **all pass**
   - `flutter build appbundle --release` (or `flutter build apk --debug`) → **builds cleanly**
