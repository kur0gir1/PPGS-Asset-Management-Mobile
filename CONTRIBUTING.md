# Contributing to PPGS Asset Management Mobile

Thank you for helping improve **PPGS Asset Management Mobile (Assetory)** for La Consolacion College Bacolod.

## Prerequisites

- **Flutter:** `3.50.x` or compatible stable (`Dart ^3.14.0`)
- **Java:** JDK `21` (required by Android Gradle Plugin `9.3.1` release lint)
- **Android SDK:** Android platform tools & SDK configured for Android builds

## Local Setup

1. Clone the repository and copy the environment template:
   ```bash
   cp .env.example .env
   ```
2. Fill in `API_BASE_URL`, `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, and `GITHUB_REPO` inside `.env`.
   - **Never commit `.env`, `android/key.properties`, `*.jks`, or `*.keystore`.**
3. Fetch packages and run the app:
   ```bash
   flutter pub get
   flutter run --dart-define-from-file=.env
   ```

## Architecture & Conventions

- `lib/core/` — Configuration (`app_config.dart`), RBAC role helpers, status constants, Assetory Light/Dark color tokens (`app_colors.dart`, `app_theme.dart`), QR parser, warranty & currency helpers.
- `lib/data/` — Models, SQLite offline mirror & FIFO outbox (`offline_database.dart`), repositories, `SyncService`, `UpdateService`, `PdfReportService`, and API/RPC clients.
- `lib/routing/` — `GoRouter` setup and role-based route guards.
- `lib/ui/` — Shared widgets (`lib/ui/core/widgets/`) and feature views/view-models (`auth`, `home`, `scanner`, `catalog`, `asset_detail`, `repair`, `settings`).
- [spec.md](spec.md), [docs/PALETTE.md](docs/PALETTE.md), and [docs/RELEASE.md](docs/RELEASE.md) — Canonical product spec, contrast-verified colour tokens, and release runbook.

### Engineering Rules

- **Design Tokens:** Use `context.semanticColors` / `Theme.of(context).colorScheme` aligned with [docs/PALETTE.md](docs/PALETTE.md); avoid hardcoded colors inside feature widgets.
- **Supabase/Backend Source of Truth:** Offline writes go through the SQLite mirror + FIFO outbox and reconcile via `SyncService`; preserve all non-status asset fields when calling `PATCH /api/asset/update/:id`.
- **Camera Lifecycle:** Keep `MobileScanner` stopped whenever the user is outside an active scanner route, viewing a result sheet, or backgrounded.
- **Testing:** Add or update unit/widget tests for non-trivial logic, parsers, repositories, sync behavior, or UI workflows.

## Required Pre-PR Verification

All three commands must exit with code `0` before opening a pull request:

```bash
flutter analyze
flutter test
flutter build apk --debug --dart-define-from-file=.env
```

## Pull Request Checklist

- [ ] No secrets, `.env`, or signing key files appear in `git status`.
- [ ] `flutter analyze` passes with `No issues found!`.
- [ ] `flutter test` passes all unit and widget tests.
- [ ] Changes stay aligned with [spec.md](spec.md) and [docs/PALETTE.md](docs/PALETTE.md).
