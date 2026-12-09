# PPGS Asset Management Mobile — Unified Specification

- **Project Name:** PPGS Asset Management Mobile (`ppgs_asset_management_mobile`)
- **Organization:** Physical Plant & General Services (PPGS) — La Consolacion College Bacolod (LCCB)
- **Target Platform:** Flutter (Android & iOS)
- **Status:** Living Document / Single Source of Truth
- **Version:** 1.0.0
- **Canonical Timezone Anchor:** `Asia/Manila` (`UTC+8`)

---

## 1. Executive Summary

PPGS Asset Management Mobile unifies two legacy Expo/React Native applications — `PPGS-Asset-Mobile` (QR/barcode asset & room inventory scanning, catalog browsing, status updates, PDF export) and `PPGS-Asset-Notifications` (account self-registration and 3-step repair request submission) — into a single, role-adaptive Flutter application backed by the canonical `PPGS-Asset-Management` backend API (`https://ppgs-assetory.vercel.app/api`) and Supabase PostgREST RPC (`mobile_register`).

### Core Architecture & Resilience Guarantees
- **Single-App Role-Adaptive Experience:** One binary serves all 5 institutional roles (`admin`, `staff`, `office`, `student_assistant`, `teacher`) with navigation shells and write capabilities enforced both in-app and server-side.
- **Offline SQLite Backup & Supabase-Authoritative Sync:** Assets, rooms, and categories are mirrored locally in SQLite (`sqflite`) for full read, search, QR/Room lookup, and status/repair queueing without Wi-Fi. When connectivity returns, a FIFO outbox drains queued mutations to the backend and refreshes the local SQLite mirror from Supabase as the single source of truth.
- **Environment-Injected Configuration:** Backend URLs and Supabase publishable keys are loaded from `.env` (gitignored) or `--dart-define` flags via `flutter_dotenv` and `AppConfig` — zero secrets are hardcoded in source or committed to version control.
- **Layered MVVM Architecture:** Strict separation across `core/` (config, constants, theme, utilities), `data/` (immutable models, HTTP/PostgREST/PDF/secure storage services, repositories), `routing/` (`GoRouter` with auth & role redirects), and `ui/` (`ChangeNotifier` ViewModels + lean Views).
- **Safe Partial-Status Preservation:** Because `PATCH /api/asset/update/:id` in `assetController.js` overwrites core `tbl_asset_details` and `tbl_assets` fields from `req.body`, mobile status updates always fetch the latest record, send a full-field payload preserving all non-status attributes (while omitting `date_*`, `warranty_*`, `delivery_batch_id`, and `asset_image`), and re-fetch to verify persistence.
- **401 Session Hygiene & Timeouts:** JWT tokens and user profiles are stored in platform secure storage (`flutter_secure_storage`). Auth login uses a 30s timeout for serverless cold starts; standard requests use 12s. Any HTTP 401 on an authenticated call clears credentials and redirects to `/login`.

---

## 2. Technology Stack & Infrastructure

| Layer | Technology / Service | Description & Purpose |
| :--- | :--- | :--- |
| **UI Framework** | Flutter 3.50 / Dart 3.14 (Material 3) | Cross-platform Android & iOS mobile client |
| **Routing & Deep Links** | `go_router` | Declarative navigation, `StatefulShellRoute.indexedStack`, role guards, `ppgsassetmobile://` & `assetory://` handling |
| **State & DI** | `ChangeNotifier`, `ListenableBuilder`, `InheritedWidget` (`AppScope`) | Zero-codegen reactive MVVM state management |
| **Backend REST API** | `PPGS-Asset-Management` Express API (`https://ppgs-assetory.vercel.app/api`) | Authoritative JWT auth, RBAC, asset/room queries, status updates, repair request submissions |
| **Self-Registration RPC** | Supabase PostgREST (`/rest/v1/rpc/mobile_register`) | Mobile account creation (`office`, `staff`, `teacher`, `student_assistant`) via publishable key |
| **Networking** | `http` + `http_parser` + `connectivity_plus` | Typed JSON & multipart/form-data client with timeout, connectivity monitoring, and 401 stream |
| **Offline Database** | `sqflite` (`sqflite_common_ffi` in tests) | Local SQLite mirror (`cached_assets`, `cached_rooms`, `cached_categories`, `sync_outbox`) |
| **Environment Secrets** | `flutter_dotenv` + `--dart-define` | Runtime configuration from `.env` (gitignored) with `.env.example` template |
| **In-App Updates & CI/CD** | `package_info_plus`, `open_filex`, `url_launcher`, `crypto`, GitHub Actions | Semantic version check against GitHub Releases API, SHA-256 verification, Android APK installer, automated CI & tag release workflows |
| **Secure Storage** | `flutter_secure_storage` | Encrypted storage for JWT (`auth_token`) and `UserProfile` (`auth_user`) |
| **QR / Barcode Scanner** | `mobile_scanner` | Camera scanner for QR, Code 128, Code 39, EAN-13, PDF417 with torch control |
| **Image Picker** | `image_picker` | Camera capture & gallery selection with 1600px max dimension, 65% JPEG compression |
| **PDF Export** | `pdf` + `printing` | On-device PDF asset report generation and native share/print sheet |
| **Localization & Dates** | `intl` | `₱` PHP currency formatting and `Asia/Manila` date handling |

---

## 3. User Roles & Feature Specifications

### Role Hierarchy
```text
PPGS Mobile Users
├── admin               (Global Inventory + Status Edit + Scanner + PDF + Repair Desk)
├── staff               (Global Inventory + Status Edit + Scanner + PDF + Repair Desk)
├── office              (Room-Scoped Inventory + Status Edit + Scanner + PDF + Repair Desk)
├── student_assistant   (Global Inventory View-Only + Scanner + PDF; No Edit, No Repair)
└── teacher             (Repair Desk + Step-1 QR Lookup ONLY; Blocked from Inventory/Scanner)
```

### Capability Matrix

| Capability | `admin` | `staff` | `office` | `student_assistant` | `teacher` |
| :--- | :---: | :---: | :---: | :---: | :---: |
| Sign In (`POST /user/auth`) | Yes | Yes | Yes | Yes | Yes |
| Self-Register (`mobile_register`) | No (excluded) | Yes | Yes | Yes | Yes |
| Home Dashboard (7 Status KPIs + Recent) | Global | Global | Room-scoped | Global | Blocked |
| QR / Barcode Scanner (Asset & Room QR) | Global | Global | Room-scoped | Global (Read-only) | Repair lookup only |
| Category Catalog & Search | Global | Global | Room-scoped | Global | Blocked |
| Asset Detail & PDF Export | Global | Global | Room-scoped | Global (View-only banner) | Blocked |
| Update Asset Status (`PATCH /asset/update/:id`) | Global | Global | Assigned `room_ids` only | Blocked | Blocked |
| Submit Repair Request (`POST /notification`) | Yes | Yes | Assigned `room_ids` / own | Blocked (`blockStudentAssistantModification`) | Yes |

### Role Normalization Rules (`normalizeRole`)
Matches `backend/middleware/auth.js`:
- Contains `admin` -> `admin`
- Contains `student` or equals `sa` -> `student_assistant`
- Contains `teacher` or `faculty` -> `teacher`
- Contains `staff`, `ntp`, `non_teaching`, `personnel`, `janitor`, or equals `other` -> `staff`
- Contains `office`, `department`, ends with `_user`, or equals `user` / fallback -> `office`

---

## 4. Data Architecture & Schemas

### 4.1 Remote Database Tables (PostgreSQL / Supabase via Express API)
Derived from `PPGS-Asset-Management/backend/config/sqlite.js` and controllers:
- **`tbl_users`**: `id`, `first_name`, `last_name`, `username` (unique), `password` (bcrypt), `role`, `is_deleted`, `created_at`, `updated_at`.
- **`tbl_user_rooms`**: `id`, `user_id`, `room_id`, `assigned_at`, `is_deleted` (assigns `office` users to specific rooms).
- **`tbl_buildings` / `tbl_floors` / `tbl_rooms`**: Spatial hierarchy (`building -> floor -> room`).
- **`tbl_category`**: `id`, `name`, `shortcut`, `subcategories`, `is_deleted`.
- **`tbl_suppliers`**: `id`, `name`, `contact_number`, `description`, `is_deleted`.
- **`tbl_asset_details`**: `id`, `asset_code` (unique), `name`, `subcategory`, `brand`, `serial_number`, `description`, `price`, `supplier_id`, `date_purchased`, `date_delivered`, `warranty_months`, `warranty_end_date`, `warranty_provider`, `delivery_batch_id`, `quantity`, `is_deleted`.
- **`tbl_assets`**: `id`, `asset_details_id`, `status`, `category_id`, `room_id`, `encoded_by`, `is_printed`, `asset_image`, `is_deleted`, `created_at`, `updated_at`.
- **`tbl_asset_specifications`**: `id`, `asset_details_id`, `spec_name`, `spec_value`, `is_deleted`.
- **`tbl_notification`** (Repair Requests): `id`, `request_code` (`RR-YYYY-NNNN`), `sender_id`, `sender_name`, `sender_role`, `message`, `image`, `location`, `asset_id`, `asset_code`, `asset_name`, `room_id`, `room_name`, `building_name`, `status`, `remarks`, `repair_cost`, `parts_replaced`, `updated_by`, `updated_by_name`, `created_at`, `updated_at`, `is_deleted`.

### 4.2 REST API & RPC Endpoints
- `POST /api/user/auth` (Public, 30s timeout) -> `{ token, user: { id, username, first_name, last_name, role, room_ids } }`
- `POST {SUPABASE_URL}/rest/v1/rpc/mobile_register` (Publishable key headers) -> `{ p_username, p_first_name, p_last_name, p_role, p_password }`
- `GET /api/asset` (Auth) -> Enriched asset array scoped by `loadAssetScope`
- `GET /api/asset/:id` (Auth) -> Single asset with `specifications`, `movement_history`, `repair_history`, `cumulative_repair_cost`, `exceeds_replacement_threshold`
- `PATCH /api/asset/update/:id` (Auth, `admin`/`staff`/`office`) -> Updates asset & status
- `GET /api/room` (Auth) -> Active rooms with `floor_name`, `building_id`, `building_name`
- `GET /api/category` (Auth) -> Active categories
- `GET /api/sync/status` (Auth) -> `{ isOnline, mode }`
- `POST /api/notification` (Auth, `admin`/`staff`/`office`/`teacher`) -> JSON or `multipart/form-data` (`asset_image` file field)

### 4.3 Local Secure Storage & SQLite Offline Database Schema
| Key | Storage | Format | Purpose |
| :--- | :--- | :--- | :--- |
| `auth_token` | `FlutterSecureStorage` | JWT String | Bearer token for `PPGS-Asset-Management` API |
| `auth_user` | `FlutterSecureStorage` | JSON (`UserProfile`) | Cached user identity, role, and `room_ids` |
| `theme_mode` | `FlutterSecureStorage` | `'system' \| 'light' \| 'dark'` | User theme preference |

**Local SQLite Database (`ppgs_asset_offline.db`):**
- `cached_assets (id INTEGER PRIMARY KEY, asset_code TEXT, room_id INTEGER, category_name TEXT, status TEXT, payload_json TEXT NOT NULL, updated_at TEXT NOT NULL)`
- `cached_rooms (id INTEGER PRIMARY KEY, name TEXT NOT NULL, floor_id INTEGER, floor_name TEXT, building_id INTEGER, building_name TEXT, updated_at TEXT NOT NULL)`
- `cached_categories (name TEXT PRIMARY KEY, updated_at TEXT NOT NULL)`
- `sync_outbox (id INTEGER PRIMARY KEY AUTOINCREMENT, operation_type TEXT NOT NULL, entity_id INTEGER, payload_json TEXT NOT NULL, attachment_bytes BLOB, attachment_filename TEXT, attachment_mime TEXT, created_by_user_id INTEGER NOT NULL, created_at TEXT NOT NULL, retry_count INTEGER NOT NULL DEFAULT 0, last_error TEXT, status TEXT NOT NULL DEFAULT 'pending')`
- `sync_metadata (key TEXT PRIMARY KEY, value TEXT NOT NULL)` (`last_synced_at`)

---

## 5. Technical Workflows & Mathematical Models

### 5.1 Authentication & 401 Recovery
1. On launch, `AuthViewModel.bootstrap()` reads `auth_token` and `auth_user` from secure storage.
2. On Sign In, `POST /api/user/auth` sends `{ username, password, client: 'mobile' }`.
3. Any authenticated response returning HTTP `401` emits on `ApiClient.onUnauthorized`, clears `auth_token` & `auth_user`, resets `AuthViewModel`, and `GoRouter` redirects to `/login`.

### 5.2 Multi-Format QR / Barcode Parser (`parseScannedQrData`)
Supports all 8 payload formats emitted by web printouts, tag stickers, and deep links:
1. **JSON payload**: `{ asset_code, asset_id, id, room_id, room_name, building_name, floor_name, url, deep_link }` (recursively parses nested URLs).
2. **Custom deep links**: `ppgsassetmobile://asset/<val>`, `ppgsassetmobile://room/<id>`, `assetory://...`.
3. **Explicit room paths**: `/inventory/room/<id>`, `/dashboard/areas/room/<id>`, `/areas/room/<id>`, `/rooms/<id>`.
4. **URL query parameters**: `?q=`, `?asset_code=`, `?assetCode=`, `?code=`, `?assetId=`, `?asset_id=`, `?id=`, `?qr=room`, `?roomId=`, `?room_id=`, `?room=`, `?name=`, `?building=`, `?floor=`.
5. **URL path segments fallback**: Extracts non-reserved trailing path segments.
6. **Raw asset code or numeric DB ID fallback**: e.g., `AC-0001` or `42`.

**Asset Lookup Priority:**
1. Exact `assetCode` match (case-insensitive)
2. Exact `assetId` match
3. Exact `candidateCodes` match against `asset_code`, then `serial_number`, then numeric `id`
4. Partial substring match across searchable fields (`name`, `asset_code`, `serial_number`, `brand`, `location`, `id`)

### 5.3 Safe Status-Only Update Workflow
1. Validate requested status is in `['ordered', 'on_delivery', 'in_stock', 'in_use', 'under_maintenance', 'retired']`.
2. Verify `canEditAssetStatus(user, asset.roomId)`.
3. Fetch current asset via `GET /api/asset/:id`.
4. Send `PATCH /api/asset/update/:id` with preserved `name`, `subcategory`, `serial_number`, `brand`, `description`, `price`, `supplier_id`, `category_id`, `room_id`, `specifications` (mapped to `{ spec_name, spec_value }`), and updated `status`. Omit `date_*`, `warranty_*`, `delivery_batch_id`, and `asset_image` so backend leaves them intact.
5. Re-fetch `GET /api/asset/:id` and verify `refreshed.status == newStatus`.

### 5.4 Room Valuation & Replacement Threshold Models
- **Room Total Units:** $\text{totalUnits} = \sum_{i=1}^{n} \max(\text{quantity}_i, 1)$
- **Room Total Valuation:** $\text{totalValuation} = \sum_{i=1}^{n} \text{price}_i \times \max(\text{quantity}_i, 1)$
- **30% Repair-vs-Replacement Threshold:** Computed by backend and surfaced in Asset Detail:
  $$\text{repairCostRatio} = \frac{\text{cumulativeRepairCost}}{\text{assetPrice}}, \quad \text{flagged} \iff \text{round}(\text{cumulativeRepairCost} \times 100) \ge \text{round}(\text{assetPrice} \times 30)$$
- **Warranty Evaluation (`Asia/Manila`):**
  - End date uses `warranty_end_date`, or `addMonths(date_delivered ?? date_purchased, warranty_months)`.
  - `daysRemaining < 0` -> `Expired`; `0 <= daysRemaining <= 30` -> `Expiring Soon`; `daysRemaining > 30` -> `Under Warranty`.

### 5.5 3-Step Repair Request Wizard & Photo Attachment
- **Step 1 (Asset & Location):** Optional QR scan (`QrLookupScannerPage`), manual code/QR URL lookup, Asset picker modal, Room picker modal, Exact Location / Spot (max 255 chars).
- **Step 2 (Issue Details):** Read-only Requester & Role, required Issue Description (1–4000 chars), optional Photo Attachment (`image_picker` with `maxWidth: 1600, maxHeight: 1600, imageQuality: 65`). Validates `bytes.length <= 5 * 1024 * 1024` and extension in `.jpg/.jpeg/.png/.webp`.
- **Step 3 (Verify & Submit):** Summary card review; submits JSON (no image) or `multipart/form-data` with field `asset_image` (with image) to `POST /api/notification`.

### 5.6 Offline SQLite Backup & Supabase-Authoritative Sync Lifecycle
1. **Online Read-Through Mirroring:** Successful `GET /asset`, `GET /room`, and `GET /category` responses replace the corresponding SQLite cache tables and record `last_synced_at`. Any pending `sync_outbox` status updates for the active user are overlaid on top so local UI reflects queued changes until synced.
2. **Offline Fallback:** On transport/timeout errors (`ApiException.isNetworkError == true`), inventory reads, search, QR/Room lookups, and Repair Wizard reference pickers transparently serve from SQLite (`cached_assets`, `cached_rooms`, `cached_categories`).
3. **Offline Write Queue (`sync_outbox`):**
   - `update_asset_status`: When offline, replaces any prior pending status update for the same `(entity_id, user_id)`, optimistically updates `cached_assets`, and marks `queuedOffline = true`.
   - `submit_repair_request`: When offline, stores the validated payload and compressed photo bytes (`attachment_bytes`) in `sync_outbox`.
   - HTTP 4xx/auth/permission errors are **never** queued and surface immediately.
4. **Auto-Sync & Source-of-Truth Reconciliation:** When connectivity returns (or user triggers manual sync / pull-to-refresh), `SyncService` drains `sync_outbox` in FIFO order:
   - Status updates execute `pushStatusUpdateOnline` (fetching the latest Supabase asset record first so remote non-status edits are preserved, then `PATCH /asset/update/:id`, then `GET /asset/:id` verification).
   - Repair requests execute `pushRepairRequestOnline` (JSON or multipart `asset_image`).
   - After draining, `SyncService` re-fetches `GET /asset`, `GET /room`, and `GET /category` and overwrites the SQLite cache so Supabase remains the authoritative source of truth.
5. **Logout Hygiene:** Signing out clears `cached_assets`, `cached_rooms`, and `cached_categories` so data never leaks across accounts on shared devices.
- **Step 1 (Asset & Location):** Optional QR scan (`QrLookupScannerPage`), manual code/QR URL lookup, Asset picker modal, Room picker modal, Exact Location / Spot (max 255 chars).
- **Step 2 (Issue Details):** Read-only Requester & Role, required Issue Description (1–4000 chars), optional Photo Attachment (`image_picker` with `maxWidth: 1600, maxHeight: 1600, imageQuality: 65`). Validates `bytes.length <= 5 * 1024 * 1024` and extension in `.jpg/.jpeg/.png/.webp`.
- **Step 3 (Verify & Submit):** Summary card review; submits JSON (no image) or `multipart/form-data` with field `asset_image` (with image) to `POST /api/notification`.

---

## 6. Edge Cases, Risks & Mitigations

| Risk / Edge Case | Impact | Mitigation |
| :--- | :--- | :--- |
| `PATCH /asset/update/:id` nullifies omitted fields | Data loss on asset name, brand, serial, price, specs | Always fetch asset first and echo preserved fields while omitting `date_*`/`warranty_*`/`asset_image` |
| Vercel serverless cold starts on `/user/auth` | Login timeout on 10–12s limit | Dedicated 30s timeout on `/user/auth`; 12s timeout on all other routes |
| `office` user scans QR of asset/room outside assigned rooms | Unauthorized data exposure | Client filters via `canViewAsset` and backend enforces `loadAssetScope` / `requireAssetMutationAccess` |
| `student_assistant` tries to submit repair or edit status | Server returns 403 | Hide Repair tab & Edit controls for `student_assistant`; guard routes in `GoRouter` |
| Oversized or unsupported repair photo | Backend 413/400 error | Compress at pick time (`1600px`, `q=65`), enforce `<= 5 MB` and `.jpg/.png/.webp` before upload |
| Camera permission denied on scanner | Black screen or crash | Render branded permission fallback card with retry / app settings action |

---

## 7. Security & Access Control Blueprint

- **No Hardcoded or Committed Secrets:** Runtime secrets (`API_BASE_URL`, `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`) are loaded from `.env` (gitignored, templated via `.env.example`) or `--dart-define` flags via `AppConfig`. Only `SUPABASE_PUBLISHABLE_KEY` is used for `mobile_register`; all privileged operations go through Express JWT endpoints.
- **No Admin Self-Registration:** Registration UI and `mobile_register` disallow `admin` role selection.
- **Server-Enforced RBAC:** Client guards (`roles.dart` + `GoRouter` redirect) mirror Express `requireRole`, `loadAssetScope`, `requireAssetMutationAccess`, and `blockStudentAssistantModification` — backend remains the security boundary.
- **Encrypted Credential Storage:** JWT and user profile never stored in plaintext preferences.

---

## 8. Analytics & Metrics

- **Home Dashboard KPIs:** Total Assets, In Use, In Stock, Ordered, On Delivery, Under Maintenance, Retired.
- **Room Inventory Metrics:** Total Asset Records, Total Unit Count, Total Valuation (`₱`), per-room search filter.
- **Asset Health Flags:** Warranty badge (`Under Warranty`, `Expiring Soon`, `Expired`, `None`) and 30% cumulative repair threshold alert.

---

## 9. Core Reports & Exports

- **Individual Asset PDF Report (`PdfReportService`):**
  - Generated locally via `pdf` and shared/printed via `printing`.
  - Contains: Institutional Royal Blue header (`PPGS Asset Management System`), Asset Name, Asset Code, DB ID, Status Pill, Asset Information grid (Brand, Category, Serial Number, Quantity), Location grid (Building, Floor, Room, Full Location), Purchase & Warranty Details (Price in `₱`, Date Purchased, Warranty status/end date), Description, Specifications table, and `Asia/Manila` generation timestamp footer.

---

## 10. Implementation Roadmap & Milestones

1. **Milestone 1 — Spec & Palette:** Author `spec.md` and `docs/PALETTE.md`.
2. **Milestone 2 — Scaffold & Core:** Initialize Flutter Android/iOS project, bundle logos, configure camera/photo/deep-link permissions, implement config, roles, statuses, theme tokens, currency/warranty/QR utilities.
3. **Milestone 3 — Data Layer:** Implement immutable models, secure storage, `ApiClient` (with 401 stream), `SupabaseRpcService`, `PdfReportService`, `AuthRepository`, `AssetRepository`, and `RepairRepository`.
4. **Milestone 4 — Navigation & Shared UI:** Build `AppScope`, `GoRouter` with role-adaptive `StatefulShellRoute`, floating translucent bottom bar, top toast banner, status badges, and logout dialog.
5. **Milestone 5 — Feature Screens:** Build Auth (Sign In + Register), Home Dashboard, QR/Barcode Scanner (Room & Asset sheets), Category Catalog, Asset Detail + Edit Status, and 3-Step Repair Request Wizard + QR Lookup Scanner.
6. **Milestone 6 — CI/CD, In-App Updates & Verification:** Configure `.github/workflows/ci.yml` and `.github/workflows/release.yml`, implement `UpdateService` + `UpdateBanner`, write unit/widget test suite (`qr_parser_test`, `roles_test`, `asset_repository_test`, `repair_repository_test`, `update_service_test`, `widget_test`), and verify `flutter analyze`, `flutter test`, and APK build.
