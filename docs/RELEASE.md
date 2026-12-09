# Release & In-App Update Runbook

## 1. Versioning & Identifiers
- **Android Application ID:** `ph.edu.lccb.ppgs_asset_management_mobile`
- **Version Source:** `pubspec.yaml` (`1.0.0+1`), overridden in CI release builds by `--build-name` (from tag `vX.Y.Z`) and `--build-number` (`github.run_number`).

---

## 2. GitHub Secrets Required for Releases
Configure these in **GitHub Repository Settings → Secrets and variables → Actions**:

| Secret | Required | Purpose |
| :--- | :---: | :--- |
| `API_BASE_URL` | Yes | Production PPGS backend origin (e.g. `https://ppgs-assetory.vercel.app`) |
| `SUPABASE_URL` | Yes | Supabase project URL for `mobile_register` RPC |
| `SUPABASE_PUBLISHABLE_KEY` | Yes | Supabase publishable/anon key (never service-role key) |
| `ANDROID_KEYSTORE_BASE64` | Recommended | Base64-encoded `.jks` upload/release keystore (`base64 -w 0 upload-keystore.jks`) |
| `ANDROID_KEYSTORE_PASSWORD` | Recommended | Keystore password |
| `ANDROID_KEY_ALIAS` | Recommended | Signing key alias |
| `ANDROID_KEY_PASSWORD` | Recommended | Signing key password |

> [!WARNING]
> If `ANDROID_KEYSTORE_*` secrets are omitted, `release.yml` falls back to Android debug signing. Always configure a stable release keystore before distributing APKs to staff devices so in-app APK upgrades preserve app data and signature continuity.

---

## 3. Reproducible Release Workflow
1. Ensure CI (`.github/workflows/ci.yml`) is green on `main`.
2. Tag and push a semantic version tag:
   ```bash
   git tag v1.0.1
   git push origin v1.0.1
   ```
   Or trigger **Release Mobile App** manually via `workflow_dispatch` with `version_tag`.
3. `.github/workflows/release.yml` runs `flutter analyze`, `flutter test`, builds `--release` APK and AAB with `--dart-define-from-file=.env`, computes `SHA256SUMS.txt`, and publishes a GitHub Release with:
   - `ppgs-asset-mobile-v<VERSION>.apk`
   - `ppgs-asset-mobile-v<VERSION>.aab`
   - `SHA256SUMS.txt`

---

## 4. In-App Update Verification Flow
1. On launch, `PpgsAssetApp` calls `UpdateService.checkForUpdates(silent: true)` against `https://api.github.com/repos/<GITHUB_REPO>/releases/latest`.
2. `UpdateService.isNewerVersion` compares the release `tag_name` (`vX.Y.Z`) against the installed `PackageInfo.version`.
3. When a newer non-draft, non-prerelease version exists, `UpdateBanner` appears on Home and Repair screens (and users can manually check via `CheckUpdatesFooterButton`).
4. On Android, tapping **Download & Install** downloads the `.apk` to temporary storage with live progress, verifies its SHA-256 digest against `SHA256SUMS.txt` (aborting on mismatch), and launches the Android Package Installer (`REQUEST_INSTALL_PACKAGES` permission). On iOS/other platforms, it opens the GitHub Release page in the external browser.

---

## 5. Pre-Release Checklist
- [ ] `.env` and `android/key.properties` are untracked (`git status` confirms clean).
- [ ] `flutter analyze` passes with 0 issues.
- [ ] `flutter test` passes completely.
- [ ] Release tag matches `vX.Y.Z` semantic format.
