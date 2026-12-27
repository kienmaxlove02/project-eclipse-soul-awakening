# DEVELOPMENT.md – PROJECT ECLIPSE: SOUL AWAKENING

## Environment Status
- **Project Path**: `C:\Users\kiend\Documents\eclipse`
- **Godot CLI**: `E:\Godot_v4.8-stable_win64_console.exe` (`4.8.stable.official.6b1d9928d`)
- **Codex CLI**: `C:\Users\kiend\AppData\Local\OpenAI\Codex\bin\d4f3af0af09861c7\codex.exe` (`codex-cli 0.180.0-alpha.5.1`)
- **Android Build Toolchain**:
  - OpenJDK 25.0.5 LTS (`C:\Program Files\Eclipse Adoptium\jdk-25.0.5.10002-hotspot`)
  - Android SDK (`C:\Users\kiend\AppData\Local\Android\Sdk` — `build-tools;36.1.0`, `platforms;android-36`, `cmdline-tools`)
  - Godot 4.8.stable Android Export Templates (`%APPDATA%\Godot\export_templates\4.8.stable`)
  - Debug Keystore (`C:\Users\kiend\.android\debug.keystore`)
- **Git**: Branch `main`, clean milestone checkpoints for every stage.

## Roadmap & Progress

| Phase | Scope | Status |
| :--- | :--- | :--- |
| Battle 01 | Prototype chiến đấu text 3v3 cơ bản | Completed |
| Battle 02 | Unit Sprite/HP/Animation, đội hình 5v5, ElementChart, BattleManager, tốc độ x1/x2, Victory/Defeat | Completed (`2840603`) |
| Battle 03 | 64 Kỹ năng (Basic/Active/Passive/Ultimate), thanh Nộ, 7 trạng thái (Burn/Freeze/Poison/Shield/Heal/Stun/Rage), Soul Resonance | Completed (`dab575c`) |
| Save System & Autoloads | `SaveManager` (JSON), `GameManager` (tài nguyên, nâng cấp, trang bị, đội hình, Gacha, 7 chương Campaign, Idle AFK) | Completed (`8ce2bd6`) |
| Hero System | Danh sách 10 anh hùng, nâng cấp cấp độ/sao, 4 ô trang bị, xếp đội hình 5v5 & Soul Resonance trực tiếp | Completed (`58a8cac`) |
| Summon System | Gacha x1/x10, tỷ lệ SSR 4% / SR 26% / R 70%, bảo hiểm x10 SR+, Pity SSR 50 lượt, chuyển trùng thành Mảnh | Completed (`58a8cac`) |
| Campaign | Bản đồ 7 chương (7 Mảnh Soul Core của Elarion) với Boss riêng, thưởng vượt lần đầu & thưởng lặp lại | Completed (`1d0b7cf`) |
| Lobby & Navigation | Lobby trung tâm, theo dõi 7 Mảnh Soul Core, Rương quà Idle AFK thời gian thực, nút Back Android | Completed (`1d0b7cf`) |
| Visual Art & Audio | 15 sprite PNG 256×256 nguyên bản (10 anh hùng + 5 kẻ địch), icon Eclipse, `AudioManager` 16-bit PCM | Completed (`be4c1ca`) |
| Android APK Build | Cấu hình `export_presets.cfg`, ETC2/ASTC, đóng gói & ký số `PROJECT_ECLIPSE_SOUL_AWAKENING.apk` | Completed & Verified |
| iOS Build | Chuẩn bị phát hành iOS (cần macOS + Xcode) | Future Phase |

## Release Artifact – Android APK v1.0.0
- **APK File**: `C:\Users\kiend\Documents\eclipse\builds\PROJECT_ECLIPSE_SOUL_AWAKENING.apk`
- **Package ID**: `com.eclipse.soulawakening`
- **App Name**: `PROJECT ECLIPSE: Soul Awakening`
- **Version**: `1.0.0` (code `1`)
- **Architectures**: `arm64-v8a` + `armeabi-v7a`
- **Orientation**: `sensor_landscape` (Immersive Fullscreen 1280×720 `canvas_items` / `expand`)
- **Renderer**: `GL Compatibility` + `ETC2/ASTC` VRAM texture compression
- **APK Size**: `54.74 MB`
- **Signature Verification (`apksigner verify --verbose`)**: **PASS** (`APK Signature Scheme v2: true`, `v3: true`, exit code `0`).

## Full End-to-End QA Summary (Godot 4.8 Headless CLI)
- Asset import (`--headless --import`): **PASS** (all 15 PNG sprites, `icon.svg`, all scenes and scripts, 0 errors).
- End-to-end automated game test (`qa_full_game.gd`, `--fixed-fps 60`):
  - All 3 autoloads (`SaveManager`, `GameManager`, `AudioManager`) verified.
  - All 15 character PNG textures (`256×256`) verified loaded into `UnitData`.
  - Lobby boot, live Idle AFK reward claim, Hero Level Up + Weapon Gear Upgrade + Formation swap verified.
  - Summon x10 Gacha + Pity + Audio SFX verified.
  - Disk JSON Save/Load round-trip verified.
  - Campaign Stage 1 → 5v5 Battle (`VICTORY` at Round 5) → Soul Core Shard 1/7 unlocked + Stage 2 unlocked + rewards granted verified.
  - Android hardware Back routing (`Battle → Campaign → Lobby`) verified.
  - Result: `FULL_E2E_QA_PASSED` (exit code `0`).

## Optimization, Cloud & Release Pipeline (Steps 1–7 Completed)
- **Step 2 (Local Optimization & Android Export, `6e649fa`)**:
  - Compressed all 15 character sprites to Lossy WebP (`1,178.3 KB` → `345.4 KB`, **-70.7%**).
  - Converted `AudioManager` to lazy PCM rendering; added static `StyleBoxFlat` caching in `unit.gd` and texture caching in `battle_roster.gd`.
  - Enabled `INTERNET` + `ACCESS_NETWORK_STATE` permissions, switched to `arm64-v8a` (`54.74 MB` → `27.18 MB` Debug, ~25 MB Release), removed hardcoded keystore paths from `export_presets.cfg`, excluded `*.md,*.txt,supabase/*,docs/*,tools/*`.
- **Step 3 (Supabase + RLS, `de9afeb`, `8b6b24f`)**:
  - Provisioned dedicated Supabase project `eclipse-soul-awakening` (`gfdvlkisztjknovmhbol`, `ap-southeast-1`).
  - Applied `supabase/schema.sql` (`profiles`, `player_saves`, `leaderboard`), forced RLS on all 3 tables, least-privilege grants, revoked trigger `EXECUTE` from `anon`/`authenticated` (**0 Security Advisor warnings**).
  - Connected `autoload/cloud_sync.gd` + `scenes/ui/cloud_modal.tscn` using **Publishable Key only** (with runtime guard blocking `sb_secret_` / `service_role`).
- **Step 4 (Cloudinary Lazy WebP + Cache, `f07f337`)**:
  - Added `autoload/remote_art.gd`: lazy-loads large optional backdrops (`battle_bg`, `summon_banner`) using `f_webp,q_auto,w_<max_w>,c_limit`, caches to `user://remote_cache/`, and falls back to local Eclipse art offline/on error.
- **Step 5 (Offline-First & Auto-Reconnect Sync, `464eebd`)**:
  - Added persistent `updated_at` + `pending_cloud_sync` flags in `GameManager`, 3s debounce + 20s retry + focus/resume auto-sync in `CloudSync`, conflict resolution preserving newer/higher progress, and live Lobby sync badge (`CLOUD ✓` / `OFFLINE ↻`).
- **Step 6 (Landing Page & GitHub Releases, `83ad9c4`)**:
  - Created `docs/index.html` + `docs/favicon.svg` (GitHub Pages ready) fetching latest `.apk` version/size/link automatically from GitHub Releases + 4-step Android install guide.
- **Step 7 (Secret Hygiene & Release Keystore Pipeline)**:
  - Hardened `.gitignore` against `*.keystore`, `*.jks`, `*.p12`, `.env`, `keystore.properties`.
  - Audited repository for leaked secrets (0 secret keys, 0 keystore files tracked).
  - Created `tools/build_release_apk.ps1` using `GODOT_ANDROID_KEYSTORE_RELEASE_*` environment variables (never writes passwords to disk/Git) + `apksigner verify` + SHA-256 output.
