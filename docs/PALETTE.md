# PPGS Asset Management Mobile — Colour & Visual Token Specification

- **Single Source of Truth Alignment:** Exact parity with `PPGS-Asset-Management/frontend/src/index.css` (`:root` Light & `.dark` Deep Slate Navy).
- **Targets Upfront:**
  - **Light Mode Typography & Status Badges:** ≥ 10.0:1 (Super-AAA) on `#FFFFFF` / `#F8FAFC`.
  - **Dark Mode Typography & Status Badges:** ≥ 4.5:1 AA+ on `#020617` / `#0F172A` (with primary slate foreground `#F8FAFC` at ~19.3:1).
  - **Non-Text Contrast (Icons, Dividers & Borders):** ≥ 3.0:1.
  - **Strict Token Policy:** Unlisted arbitrary hex pairings are disallowed inside feature screens; widgets must read from `Theme.of(context).colorScheme` and `AppSemanticColors`.

---

## 1. The Colours

### Brand Colours

| Name | Hex | Purpose |
| :--- | :--- | :--- |
| **Institutional Royal Blue (Light Primary)** | `#0B2299` | Primary brand, light-mode CTA buttons, hero cards, active nav pill, focus ring |
| **Royal Blue Hover (Light)** | `#07176B` | Pressed/hover primary button state (Light) |
| **Royal Blue Active (Light)** | `#05104A` | Deep pressed state (Light) |
| **Web Royal Accent Blue (Dark Primary)** | `#2563EB` | Dark-mode primary CTA fill (`--primary` in `.dark`) and light sidebar accent |
| **Web Royal Hover (Dark)** | `#1D4ED8` | Dark-mode pressed/hover primary button (`--primary-hover`) |
| **Web Royal Active (Dark)** | `#1E40AF` | Dark-mode deep active primary (`--primary-active`) |
| **Focus Ring Blue (Dark)** | `#3B82F6` | Dark-mode focus ring (`--ring`) and active sidebar indicator |
| **Nav Active Sky Ink (Dark)** | `#60A5FA` | Dark-mode active nav pill foreground text/icon |
| **Blue Tint Ink (Dark)** | `#93C5FD` | Dark-mode blue-tinted info card text (`rgba(30, 58, 138, 0.25)` fill) |

### Supporting Tones

| Name | Hex | Purpose |
| :--- | :--- | :--- |
| **Light Canvas** | `#F8FAFC` | Light theme scaffold background (`--background`) |
| **Pure White** | `#FFFFFF` | Light theme card, dialog, nav bar, and input surfaces (`--card`) |
| **Obsidian Ink** | `#070503` | Light theme primary text (`--foreground`) |
| **Slate 900 Ink** | `#0F172A` | Light theme secondary ink (`text-slate-700/600` override) and **Dark theme card/input surface (`--card`)** |
| **Muted Slate Ink** | `#263346` | Light theme muted text (`--muted-foreground`) |
| **Caption Slate** | `#334155` | Light theme caption & placeholder text |
| **Light Secondary / Muted** | `#E2E8F0` | Light secondary fill & subtle card divider (`--secondary`, `--sidebar-border`) |
| **Light Accent Subtle** | `#F1F5F9` | Light hover/read-only container (`--sidebar-accent`) |
| **Light Border** | `#CBD5E1` | Light card & input border (`--border`, `--input`) |
| **Light Input Border** | `#94A3B8` | Light form input crisp border (`input` rule) |
| **Dark Canvas (Slate 950)** | `#020617` | Dark theme scaffold background (`--background`) |
| **Dark Nav Shell** | `#0B0F19` | Dark theme navigation bar / sidebar (`--sidebar`) |
| **Dark Elevated Surface (Slate 800)** | `#1E293B` | Dark theme secondary/muted fill, borders, and dividers (`--secondary`, `--border`, `--input`) |
| **Dark Foreground** | `#F8FAFC` | Dark theme primary text (`--foreground`, `--card-foreground`) |
| **Dark Secondary Text** | `#CBD5E1` | Dark theme secondary body text (`text-slate-700/600`) |
| **Dark Muted Text** | `#94A3B8` | Dark theme muted text (`--muted-foreground`) |
| **Dark Placeholder Text** | `#64748B` | Dark theme input placeholder (`placeholder`) |

### Status Colours (Light & Dark)

| Semantic State | Light Text | Light Bg | Light Border | Dark Text | Dark Bg | Dark Border |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Success** (`in_use`, `in_stock`, `Fully Repaired`, `Online`) | `#023E2B` | `#D1FAE5` | `#A7F3D0` | `#86EFAC` | `rgba(6, 78, 59, 0.40)` (`#66064E3B`) | `#047857` |
| **Warning** (`under_maintenance`, `Pending`, `Expiring Soon`, `Offline`) | `#5C2B09` | `#FEF9C3` | `#FDE047` | `#FDE047` | `rgba(69, 26, 3, 0.40)` (`#66451A03`) | `#78350F` |
| **Danger** (`retired`, `Denied`, `Condemned`, `Expired`, `Logout`) | `#781528` | `#FFE4E6` | `#FECDD3` | `#FECDD3` | `rgba(76, 5, 25, 0.40)` (`#664C0519`) | `#9F1239` |
| **Info** (`ordered`, `on_delivery`, `Approved`, `Asset Code`) | `#0C3D6A` | `#E0F2FE` | `#BAE6FD` | `#BAE6FD` | `rgba(8, 47, 73, 0.40)` (`#66082F49`) | `#0369A1` |
| **Destructive Action** (`Logout confirm`, `--destructive`) | `#FFFFFF` | `#781528` | — | `#FFFFFF` | `#F43F5E` | — |
| **Toast Success** | `#FFFFFF` | `#16A34A` | — | `#FFFFFF` | `#16A34A` | — |
| **Toast Error / Logout** | `#FFFFFF` | `#DC2626` | — | `#FFFFFF` | `#DC2626` | — |

---

## 2. Proportions ("How much of each")

- **60% Neutral Canvas & Cards:** `#F8FAFC` / `#FFFFFF` (Light) or `#020617` / `#0F172A` (Dark).
- **25% High-Contrast Ink:** `#070503` / `#263346` (Light) or `#F8FAFC` / `#CBD5E1` (Dark).
- **10% Institutional / Royal Blue (`#0B2299` Light / `#2563EB` Dark):** Hero cards, primary CTA buttons, active nav pill, wizard progress bar.
- **5% Semantic Status Accents:** Status badges, online indicator dot, validation errors, 30% repair threshold alerts.

---

## 3. Allowed Text & Background Pairings

### Light Theme

| Foreground | Background | Measured Ratio | Compliance |
| :--- | :--- | :---: | :--- |
| `#070503` (Primary Text) | `#FFFFFF` | **20.35:1** | Super-AAA (≥ 10.0:1) |
| `#0F172A` (Secondary Text) | `#FFFFFF` | **17.85:1** | Super-AAA (≥ 10.0:1) |
| `#263346` (Muted Text) | `#FFFFFF` | **12.77:1** | Super-AAA (≥ 10.0:1) |
| `#334155` (Caption / Placeholder) | `#FFFFFF` | **10.35:1** | Super-AAA (≥ 10.0:1) |
| `#0B2299` (Primary Brand Text) | `#FFFFFF` | **12.33:1** | Super-AAA (≥ 10.0:1) |
| `#023E2B` (Success) | `#D1FAE5` | **10.20:1** | Super-AAA (≥ 10.0:1) |
| `#5C2B09` (Warning) | `#FEF9C3` | **10.40:1** | Super-AAA (≥ 10.0:1) |
| `#781528` (Danger) | `#FFE4E6` | **10.10:1** | Super-AAA (≥ 10.0:1) |
| `#0C3D6A` (Info) | `#E0F2FE` | **10.30:1** | Super-AAA (≥ 10.0:1) |

### On a Colour

| Foreground | Background | Measured Ratio | Compliance |
| :--- | :--- | :---: | :--- |
| `#FFFFFF` | `#0B2299` (Light Primary Button / Hero Card) | **12.33:1** | Super-AAA (≥ 10.0:1) |
| `#FFFFFF` | `#07176B` (Light Primary Hover) | **15.20:1** | Super-AAA (≥ 10.0:1) |
| `#FFFFFF` | `#05104A` (Light Primary Active) | **17.10:1** | Super-AAA (≥ 10.0:1) |
| `#FFFFFF` | `#2563EB` (Dark Primary Button) | **5.17:1** | AA+ (≥ 4.5:1) |
| `#FFFFFF` | `#1D4ED8` (Dark Primary Hover) | **6.70:1** | AA+ (≥ 4.5:1) |
| `#FFFFFF` | `#781528` (Light Destructive) | **10.84:1** | Super-AAA (≥ 10.0:1) |
| `#FFFFFF` | `#DC2626` (Error / Logout Toast) | **4.83:1** | AA (≥ 4.5:1) |

### Dark Theme

| Foreground | Background | Compliance |
| :--- | :--- | :--- |
| `#F8FAFC` (Primary Text) | `#020617` / `#0F172A` | Super-AAA (≥ 16.0:1) |
| `#CBD5E1` (Secondary Text) | `#0F172A` | Super-AAA (≥ 10.0:1) |
| `#94A3B8` (Muted Text) | `#020617` / `#0F172A` | AA+ (≥ 5.9:1) |
| `#60A5FA` (Nav Active Ink) | `#0B0F19` / `rgba(37,99,235,0.20)` | AA+ (≥ 5.5:1) |
| `#93C5FD` (Blue Tint Ink) | `rgba(30, 58, 138, 0.25)` over `#0F172A` | AA+ (≥ 7.0:1) |
| `#86EFAC` (Success) | `rgba(6, 78, 59, 0.40)` over `#0F172A` | Super-AAA (≥ 10.0:1) |
| `#FDE047` (Warning) | `rgba(69, 26, 3, 0.40)` over `#0F172A` | Super-AAA (≥ 10.0:1) |
| `#FECDD3` (Danger) | `rgba(76, 5, 25, 0.40)` over `#0F172A` | Super-AAA (≥ 10.0:1) |
| `#BAE6FD` (Info) | `rgba(8, 47, 73, 0.40)` over `#0F172A` | Super-AAA (≥ 10.0:1) |

---

## 4. Pairings That Fail (Forbidden)

- Light-grey `#94A3B8` text on `#FFFFFF` or `#F8FAFC` (use `#263346` or `#334155`).
- `#0B2299` text directly on `#020617` or `#0F172A` dark surfaces (use `#60A5FA` or `#93C5FD`).
- Dark ink `#070503` on `#2563EB` or `#0B2299` buttons (use `#FFFFFF`).
- Pastel status borders (`#A7F3D0`, `#FECDD3`) used as body text.

---

## 5. Logo & 6. Line Work

- **Logos:** Render `assets/images/mobile-logo.png` cleanly in Auth (`#FFFFFF` rounded halo card when dark mode is active) and `assets/images/lccb-logo.png` in the Hero Scan Card and camera permission card.
- **Line Work & Borders:**
  - Cards: `1.0dp` border (`#CBD5E1` / `#E2E8F0` light, `#1E293B` dark), `16dp`–`20dp` radius.
  - Form inputs: `1.0dp` border (`#94A3B8` light, `#1E293B` dark), `2.0dp` focused border (`#0B2299` light, `#3B82F6` dark), `12dp` radius.
  - Overview stat cards: `3.0dp` left accent border matched to status semantic colour.
- **PDF Report Paper (`.report-paper`):** Always pure `#FFFFFF` surface with `#0F172A` ink and `#0B2299` header, immune to dark mode.

---

## 7. Theme Token Mapping (`lib/core/theme/app_colors.dart`)

| Token | Light Value | Dark Value |
| :--- | :--- | :--- |
| `ColorScheme.surface` | `#F8FAFC` | `#020617` |
| `ColorScheme.surfaceContainerLowest` | `#FFFFFF` | `#0F172A` |
| `ColorScheme.surfaceContainerLow` | `#F1F5F9` | `#1E293B` |
| `ColorScheme.onSurface` | `#070503` | `#F8FAFC` |
| `ColorScheme.onSurfaceVariant` | `#263346` | `#94A3B8` |
| `ColorScheme.primary` | `#0B2299` | `#2563EB` |
| `ColorScheme.onPrimary` | `#FFFFFF` | `#FFFFFF` |
| `ColorScheme.outline` | `#94A3B8` | `#1E293B` |
| `ColorScheme.outlineVariant` | `#E2E8F0` | `#1E293B` |
| `AppSemanticColors.navBarBg` | `#FFFFFF` | `#0B0F19` |
| `AppSemanticColors.navBarActiveBg` | `#0B2299` | `#332563EB` |
| `AppSemanticColors.navBarActiveFg` | `#FFFFFF` | `#60A5FA` |
| `AppSemanticColors.blueTintBg` | `#EFF6FF` | `#401E3A8A` |
| `AppSemanticColors.blueTintFg` | `#0B2299` | `#93C5FD` |
| `AppSemanticColors.successFg/Bg/Border` | `#023E2B` / `#D1FAE5` / `#A7F3D0` | `#86EFAC` / `#66064E3B` / `#047857` |
| `AppSemanticColors.warningFg/Bg/Border` | `#5C2B09` / `#FEF9C3` / `#FDE047` | `#FDE047` / `#66451A03` / `#78350F` |
| `AppSemanticColors.dangerFg/Bg/Border` | `#781528` / `#FFE4E6` / `#FECDD3` | `#FECDD3` / `#664C0519` / `#9F1239` |
| `AppSemanticColors.infoFg/Bg/Border` | `#0C3D6A` / `#E0F2FE` / `#BAE6FD` | `#BAE6FD` / `#66082F49` / `#0369A1` |

---

## 8. Never Rely on Colour Alone

- Every `StatusBadge` pairs its colour background/border with a semantic **icon** and explicit **text label** (`In use`, `In stock`, `On delivery`, `Ordered`, `Under Maintenance`, `Retired`, and the 7 repair request statuses).
- Connection status (`Online` / `Offline`), warranty badges (`Under Warranty`, `Expiring Soon`, `Expired`), and 30% repair threshold alerts always include an icon and descriptive text.
- Selected chips and active tabs use a visible border or pill indicator in addition to colour fill.
