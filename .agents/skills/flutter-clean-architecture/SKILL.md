---
name: flutter-clean-architecture
description: >-
  Guides structuring, organizing, and refactoring Flutter apps using a layered
  Clean Architecture inspired by MirrorConnect (core, domain, data, presentation)
  with centralized constants, typed failures, structured logging, abstract
  repository contracts, separated local/remote datasources, responsive SizeConfig
  sizing (no raw pixel magic numbers), and reusable core/widgets design-system
  components across modular feature folders. Use whenever creating, cleaning, or
  refactoring Flutter mobile UI, features, or codebases.
---

# Flutter Clean Architecture Skill

Use this architecture whenever building, organizing, or refactoring a Flutter application so UI, business contracts, data access, and responsive design-system primitives remain cleanly decoupled, consistent across all screen sizes, and simple to maintain.

## 1. Layered Directory Layout (`lib/`)

```text
lib/
├── main.dart                         # Minimal bootstrap: LogService, prefs, SDK init, runApp
├── app.dart                          # MaterialApp.router + SizeConfig.init + Theme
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
│   ├── utils/
│   │   └── size_config.dart          # Responsive sizing functions (NEVER hardcode raw px!)
│   └── widgets/                      # Reusable app-wide design system primitives
│       ├── app_bar/                  # PrimaryAppBar
│       ├── button/                   # PrimaryButton, SecondaryButton, CircularIconButton
│       ├── dialog/                   # ConfirmationDialog, SignInPromptDialog
│       ├── input_field/              # BorderedInputField, VoiceDictateButton
│       ├── surface/                  # SurfaceCard, SectionLabel
│       └── keyboard_dismiss_on_tap.dart
├── domain/                           # Pure Dart contracts & entities (no Flutter UI / HTTP)
│   ├── entities/                     # Immutable domain entities & enums
│   └── repositories/                 # Abstract repository interfaces (contracts)
├── data/                             # Concrete I/O, DTO parsing, DI wiring
│   ├── datasources/
│   │   ├── local/                    # SharedPreferences / local persistence datasources
│   │   └── remote/                   # Supabase / HTTP REST remote datasources
│   ├── providers/                    # Dependency Injection providers (Riverpod / GetIt)
│   └── repositories/                 # Concrete *_repository_impl.dart implementing domain contracts
└── presentation/
    └── features/
        └── <feature_name>/           # One folder per product feature
            ├── controller/           # Riverpod Notifier / BLoC / Controller + State
            ├── screen/               # Top-level screen widget (thin composition)
            └── widgets/              # Feature-specific widgets (1 focused widget per file)
```

## 2. Presentation Layer & Design System Rules

### A. Responsive Sizing with `SizeConfig` (Zero Magic Numbers)
NEVER scatter raw hardcoded pixel numbers (`EdgeInsets.all(16)`, `SizedBox(height: 22)`, `fontSize: 14`, `BorderRadius.circular(20)`) directly across screens and widgets. Always compute dimensions via `SizeConfig` so layouts scale consistently from compact phones to large screens:
- **Initialize once** in `app.dart`'s `MaterialApp.builder` (`SizeConfig.init(context)`) with safe default fallback dimensions (`375 × 812`) so unit/widget tests never crash.
- **Width & Height**: Use `SizeConfig.relativeWidth(percent)` / `SizeConfig.relativeHeight(percent)` (or `SizeConfig.w(...)` / `SizeConfig.h(...)`) for margins, paddings, widths, and heights.
- **Spacers**: Use `SizeConfig.verticalSpacer(percent)` and `SizeConfig.horizontalSpacer(percent)` instead of raw `SizedBox(height: 20)` / `SizedBox(width: 12)`.
- **Typography & Radii**: Use `SizeConfig.sp(size)` (clamped responsive font scale based on 375px reference width) for text sizes and `SizeConfig.r(radius)` for border radii and icon sizes.

### B. Build Reusable Components Once in `core/widgets/`
Whenever a UI element appears on **2 or more screens**, extract it into `core/widgets/` and reuse it everywhere — NEVER copy-paste button styles, app bars, cards, or confirmation dialogs per screen:
- **Buttons (`core/widgets/button/`)**:
  - `PrimaryButton`: Primary filled CTA with `buttonText`, `onPressed`, `isLoading`, optional `icon`, and responsive `SizeConfig` padding/radius.
  - `SecondaryButton`: Secondary outlined/tonal CTA with consistent height, border, and typography.
- **App Bars (`core/widgets/app_bar/`)**:
  - `PrimaryAppBar`: Standard back button + title + optional trailing actions with consistent spacing and height.
- **Dialogs (`core/widgets/dialog/`)**:
  - `ConfirmationDialog`: Standard confirmation modal (supports destructive styling, blur backdrop, cancel/confirm actions) reused for Delete Account, Sign Out, Discard, etc.
  - `SignInPromptDialog`: Standard sign-in gate modal for guest-restricted features.
- **Surfaces & Inputs (`core/widgets/surface/`, `core/widgets/input_field/`)**:
  - `SurfaceCard`: Standard rounded surface card (`palette.surface` + `palette.border` + responsive padding & radius).
  - `KeyboardDismissOnTap`: Reusable gesture wrapper to dismiss the keyboard on form screens.

### C. Screens Read Like a Story (`screen/` + `widgets/`)
Every feature has a thin `screen/*_screen.dart` plus focused widget files inside `widgets/`:
- **A screen must read like a story from top to bottom** (~60–150 lines) so anyone opening the file immediately sees what section comes after what:
  ```dart
  ListView(
    children: [
      AccountSummaryCard(...),
      SizeConfig.verticalSpacer(2.4),
      AppearanceSelectorCard(...),
      SizeConfig.verticalSpacer(2.4),
      ReadingTextSizeCard(...),
    ],
  )
  ```
- Extract every distinct visual block (cards, banners, list tiles, composers, forms) into its own clearly named file under `presentation/features/<feature>/widgets/` (one focused widget per file).
- Presentation files MUST NEVER make direct `http` or raw database calls — always go through `domain/repositories` providers.

## 3. Architecture & Code Quality Rules

1. **Dependency Direction**:
   - `presentation` → depends on `domain` and `core`.
   - `data` → implements `domain/repositories` using `data/datasources/{local,remote}` and `core`.
   - `domain` → pure Dart only; NEVER imports Flutter widgets or HTTP/Supabase SDKs.
   - `core` → shared infrastructure only; NEVER imports `presentation` features.
2. **Centralized Constants (`core/constants/`)**:
   - Every constant class uses a private constructor (`ClassName._();`).
   - Zero hardcoded route paths, API URLs, or storage keys outside `RouteNames`, `ApiConstants`, `StorageKeys`, and `AppConstants`.
3. **Import Order**:
   - Strictly: `dart:*` → external `package:*` (alphabetical) → internal `package:<app_name>/*` (alphabetical).
4. **Typed Failures & Logging**:
   - Use `AppFailure` subclasses (`ServerFailure`, `LocalFailure`, `AuthFailure`, `ValidationFailure`) and `LogService.instance`.
5. **Simplicity First**:
   - Adapt to the project's existing state manager (Riverpod, BLoC, etc.) — avoid adding unnecessary ceremony or third-party packages.

## 4. Verification Checklist

After creating or refactoring any Flutter presentation/data layer:
1. Confirm `SizeConfig.init(context)` is wired at app root (`app.dart`).
2. Confirm reused buttons, app bars, cards, and dialogs live in `core/widgets/` and are shared across screens.
3. Run `flutter analyze` → **0 issues**.
4. Run `flutter test` → **all tests pass**.
5. Run `flutter build appbundle --release` (or `flutter build apk --debug`) → **builds cleanly**.
