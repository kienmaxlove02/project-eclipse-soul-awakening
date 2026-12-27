# DEVELOPMENT.md – PROJECT ECLIPSE: SOUL AWAKENING

## Environment Status
- **Project Path**: `C:\Users\kiend\Documents\eclipse`
- **Godot CLI**: `E:\Godot_v4.8-stable_win64_console.exe` (`4.8.stable.official.6b1d9928d`)
- **Codex CLI**: `C:\Users\kiend\AppData\Local\OpenAI\Codex\bin\d4f3af0af09861c7\codex.exe` (`codex-cli 0.180.0-alpha.5.1`)
- **Git**: Initialized on `main` branch (`C:\Users\kiend\Documents\eclipse\.git`).

## Roadmap & Progress

| Phase | Scope | Status |
| :--- | :--- | :--- |
| Battle 01 | Prototype chiến đấu text 3v3 cơ bản | Completed |
| Battle 02 | Unit Sprite/HP/Animation, đội hình 5v5, ElementChart, BattleManager, tốc độ x1/x2, Victory/Defeat | Completed & Committed (`2840603`) |
| Battle 03 | Skill (Basic/Active/Passive/Ultimate), thanh Nộ/Energy, 7 trạng thái (Burn/Freeze/Poison/Shield/Heal/Stun/Rage), Soul Resonance | Completed & QA Verified |
| Hero System | Danh sách 10 anh hùng, chọn đội hình 5v5, nâng cấp cấp độ & trang bị | Next Up |
| Summon System | Gacha, tỷ lệ triệu hồi SSR/SR/R và pity | Pending |
| Campaign | Bản đồ, màn chơi, boss | Pending |
| Lobby | Giao diện chính kết nối Battle / Heroes / Summon / Campaign | Pending |
| Save System | `autoload/game_manager.gd`, `autoload/save_manager.gd` lưu tiến trình | Pending |
| Android / iOS Build | Đóng gói APK/AAB & chuẩn bị phát hành iOS | Pending |

## Completed Milestones

### Battle 01
- Basic 3v3 text battle prototype verified.

### Battle 02 (Git checkpoint `2840603`)
- Standardized folder structure, `AGENTS.md`, `DEVELOPMENT.md`.
- `UnitData`, `BattleUnit`, `ElementChart`, `BattleRoster`, `BattleManager`, `scenes/battle/battle.tscn`, `scenes/main/main.tscn`.
- Removed leftover root `Main.tscn`.

### Battle 03 (Completed & Verified – 2026-12-28)
- **Skill & Status Data Layer**:
  - `scripts/heroes/skill_data.gd` (`SkillData` Resource: `BASIC`/`ACTIVE`/`PASSIVE`/`ULTIMATE`, 6 `TargetType`s, 7 `StatusType`s, multipliers, cooldown, `start_energy_bonus`).
  - `scripts/battle/status_effect.gd` (`StatusEffect`: Burn, Freeze, Poison, Shield, Heal, Stun, Rage metadata, colors, DoT & CC helpers).
  - `scripts/battle/skill_library.gd` (`SkillLibrary`: 64 complete skill definitions covering all 10 canonical heroes, 5 default enemies, and fallback kit).
  - `scripts/heroes/unit_data.gd` & `scripts/battle/battle_roster.gd` wired to auto-assign all 4 skills per unit.
- **Unit UI & Combat Engine Upgrade**:
  - `scenes/battle/unit.tscn` & `scripts/battle/unit.gd`: added `EnergyBar` (0–100 gold gauge), `StatusRow` (dynamic colored status pill badges with remaining turns), Shield absorption before HP, Heal with green popups, Burn/Poison DoT ticks, Freeze/Stun skip-turn handling, Rage ATK multiplier, skill callout banners, in-place cast animation (`play_cast`), and live `set_speed_scale` animation sync.
  - `scenes/battle/battle.tscn` & `scripts/battle/battle_manager.gd`: added `ResonanceLabel`, **Soul Resonance** (`Light Resonance` / `Prismatic Harmony`), battle-start **Passive Skills**, full AI skill rotation (Ultimate → Active → Basic with cooldowns & Energy), multi-target resolution (`FRONT_ROW_ENEMIES`, `ALL_ENEMIES`, `LOWEST_HP_ALLY`, `ALL_ALLIES`, `SELF`), debuff Battle Log entries, and restart-safe death-wait timer.

### QA Verification Log – Battle 03 (Godot 4.8 Headless CLI)
- `--headless --import`: PASS (0 errors; registered `SkillData`, `StatusEffect`, `SkillLibrary`, `UnitData`, `BattleUnit`, `ElementChart`, `BattleRoster`, `BattleManager`).
- `--check-only` on all scripts: PASS (0 errors, 0 warnings).
- Automated end-to-end QA suite (`qa_battle03.gd`, `--fixed-fps 60`):
  - Verified `Light Resonance` activation (+10% HP, +10% ATK, +15 Energy)
  - Verified battle-start passives (Aegis/Lunaria Shield, Ignis Rage, Noctis/Seraphine +35 Energy → 50 total)
  - Verified Shield absorption, overflow damage, and Heal capping at `max_hp`
  - Verified Burn + Poison DoT damage without energy gain, Freeze skip-turn, and status badge expiry
  - Verified live `x2` speed toggle, mid-battle restart, and full 5v5 default match (`VICTORY` at Round 8)
  - Verified `DEFEAT` and `DRAW` (Round 30) branches
  - Result: `QA_BATTLE03_ALL_PASSED` (exit code 0).

## Next Sprint: Core Autoloads + Hero System + Lobby Shell
1. Implement `autoload/game_manager.gd` and `autoload/save_manager.gd` (owned heroes, levels, equipped formation 5v5, gold/soul shards, JSON persistence to `user://save.json`) and register them in `project.godot`.
2. Build **Hero System** (`scenes/heroes/hero_list.tscn` + `scripts/heroes/hero_screen.gd`): view all 10 heroes, inspect stats & 4 skills, level up heroes, and customize the 5-slot battle formation (2 Front / 3 Back).
3. Build **Lobby** (`scenes/lobby/lobby.tscn` + `scripts/ui/lobby.gd`) wired into `scenes/main/main.tscn` so players can navigate seamlessly between Lobby, Heroes, Battle (using their customized 5v5 team!), and future Summon / Campaign screens.
