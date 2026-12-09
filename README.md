# PPGS Asset Management Mobile (Assetory)

Official Flutter mobile client for the **La Consolacion College Bacolod (LCCB) Physical Plant & General Services (PPGS)** Asset Management system (**Assetory**). Built primarily for Android to unify QR/barcode asset auditing, category catalog lookup, offline-capable status updates, PDF asset reports, and multi-step repair requests into one mobile app.

## Features

- **Role-Based Access Control (5 Roles):**
  - **Admin / PPGS Staff:** Full inventory dashboard, QR/barcode scanner (asset & room lookup), category catalog, status updates, PDF exports, and repair requests.
  - **Office / Custodian:** Inventory and status updates strictly scoped to assigned `room_ids`.
  - **Student Assistant:** Read-only dashboard, scanner, catalog, and asset detail access (no edits or repair submissions).
  - **Teacher / Instructor:** Focused 3-step Repair Request wizard with QR asset autofill and compressed photo upload, plus Settings.
- **QR & Barcode Scanning:** Supports all 8 PPGS QR URL/JSON/deep-link/code formats (`?q=`, `?assetId=`, `?roomId=`, `/inventory/room/:id`, `ppgsassetmobile://`, `assetory://`, raw code, and numeric ID), stopping the camera automatically outside active scanner views.
- **SQLite Offline Mirror & Sync:** Mirrors assets, rooms, and categories locally in SQLite and queues status changes & repair requests (including JPEG/PNG/WEBP attachments `<= 5 MB`) into a FIFO outbox for automatic replay to Supabase/backend once connectivity returns.
- **PDF Asset Reports:** Generates formatted Assetory reports (`Asia/Manila` timestamps, `₱` currency formatting, specs table) locally using `pdf` and `printing`.
- **Settings & In-App Android Updates:** Unified `/settings` screen for Account info, Light/Dark/System theme (parity with Assetory web tokens), manual SQLite-to-Supabase sync, GitHub Releases update checking with streaming SHA-256 verification against `SHA256SUMS.txt`, and logout.

## Tech Stack

| Layer | Technology |
| :--- | :--- |
| Framework | Flutter (`3.50.x`) / Dart (`^3.14.0`), Material UI + `go_router` |
| Backend & Auth | PPGS Express API + JWT in `flutter_secure_storage`, Supabase `mobile_register` RPC |
| Offline Storage | `sqflite` local mirror & FIFO outbox, `connectivity_plus` |
| Scanner & Media | `mobile_scanner` (`7.x`), `image_picker` |
| Reports & Updates | `pdf`, `printing`, `crypto` (streaming SHA-256), `open_filex`, GitHub Releases |
| CI/CD | GitHub Actions ([CI](.github/workflows/ci.yml) & [Release Mobile App](.github/workflows/release.yml)) |

## Quick Start

1. **Install dependencies:**
   ```bash
   flutter pub get
   ```
2. **Create `.env` from the template** (`.env` is gitignored — never commit secrets):
   ```bash
   cp .env.example .env
   ```
   Set `API_BASE_URL`, `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, and `GITHUB_REPO`.
3. **Run the app:**
   ```bash
   flutter run --dart-define-from-file=.env
   ```

## Verification & Android Builds

```bash
flutter analyze
flutter test
flutter build apk --debug --dart-define-from-file=.env
```

For production release signing, GitHub Actions secrets, and tag-based Android `.apk` / `.aab` releases (`v*.*.*`), see [docs/RELEASE.md](docs/RELEASE.md).

## Documentation

- [spec.md](spec.md) — Architecture, schemas, RBAC matrix, and offline sync specification
- [docs/PALETTE.md](docs/PALETTE.md) — Contrast-verified Assetory Light & Dark colour tokens
- [docs/RELEASE.md](docs/RELEASE.md) — Android signing, CI secrets, and release workflow runbook
- [SECURITY.md](SECURITY.md) — Vulnerability disclosure & security controls
- [CONTRIBUTING.md](CONTRIBUTING.md) — Contribution guidelines & PR checklist
- [LICENSE](LICENSE) — MIT License
