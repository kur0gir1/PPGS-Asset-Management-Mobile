# Security Policy

## Supported Versions

| Version | Supported |
| :--- | :--- |
| `1.x` (latest GitHub Release) | Yes |
| `< 1.0.0` | No |

## Reporting a Vulnerability

**Do not open a public GitHub issue for security vulnerabilities.**

Instead, report security findings privately through GitHub Security Advisories:

- **GitHub Private Vulnerability Reporting:** Open `Security -> Advisories -> Report a vulnerability` in [`kur0gir1/PPGS-Asset-Management-Mobile`](https://github.com/kur0gir1/PPGS-Asset-Management-Mobile/security/advisories/new).

Please include:
- A clear description of the vulnerability and affected component/file.
- Reproduction steps or a minimal proof of concept.
- Potential impact (e.g., privilege escalation, token exposure, tampering).

We aim to acknowledge reports within **72 hours** and coordinate remediation before public disclosure.

## Security Architecture & Controls

- **Secrets & Build Configuration:** Runtime endpoints and Supabase publishable keys live in a gitignored `.env` file (or `--dart-define-from-file=.env` / GitHub Actions Secrets during CI releases). Never commit `.env`, `android/key.properties`, `*.jks`, or `*.keystore` files, and never ship Supabase service-role keys or GitHub personal access tokens in the mobile client.
- **Session & Credential Storage:** Authentication JWTs and user profiles are stored in `flutter_secure_storage` and cleared immediately on logout or any HTTP `401 Unauthorized` response.
- **Authoritative RBAC:** Client UI/router role guards (`admin`, `staff`, `office`, `student_assistant`, `teacher`) mirror the PPGS backend and Supabase PostgREST RPC (`mobile_register`), where permissions are enforced server-side.
- **Asset Update Integrity:** In-app Android APK updates downloaded by `UpdateService` stream-verify the SHA-256 digest against the release `SHA256SUMS.txt` asset and delete corrupt/mismatched files before invoking the Android Package Installer.

## Known Residual Risks & Hardening Notes

- **Local Offline Cache (`sqflite`):** Cached asset/room records and offline repair outbox payloads (including queued repair photos) rely on Android/iOS OS application-sandbox encryption rather than an additional SQLCipher passphrase.
- **Supabase Publishable Key:** The mobile bundle includes only the public Supabase publishable/anon key for self-registration (`mobile_register`); security of database rows and RPCs depends on PostgreSQL RLS policies and RPC privilege checks on the backend project.
- **Release Signing Continuity:** Distributed Android APKs share a single upload keystore (`ANDROID_KEYSTORE_*` secrets); compromised keystore material requires rotating the application signing certificate.
