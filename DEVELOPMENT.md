# DEVELOPMENT.md – PROJECT ECLIPSE: SOUL AWAKENING

## Environment Status
- **Project Path**: `C:\Users\kiend\Documents\eclipse`
- **Godot CLI**: `E:\Godot_v4.8-stable_win64_console.exe` (`4.8.stable.official.6b1d9928d`)
- **Codex CLI**: `C:\Users\kiend\AppData\Local\OpenAI\Codex\bin\d4f3af0af09861c7\codex.exe` (`codex-cli 0.180.0-alpha.5.1`)
- **Git**: Installed (`E:\Git\cmd\git.exe`), repository not yet initialized in `C:\Users\kiend\Documents\eclipse` (awaiting user confirmation to run `git init` and create initial checkpoint commit).

## Roadmap & Progress

| Phase | Scope | Status |
| :--- | :--- | :--- |
| Battle 01 | Prototype chiến đấu text 3v3 cơ bản | Completed |
| Battle 02 | Unit Sprite/HP/Animation, đội hình 5v5, ElementChart, BattleManager, tốc độ x1/x2, Victory/Defeat | Completed & QA Verified |
| Battle 03 | Skill (Basic/Active/Passive/Ultimate), hiệu ứng nguyên tố & trạng thái (Burn/Freeze/Poison/Shield/Heal/Stun/Rage) | Next Up |
| Hero System | Danh sách 10 anh hùng, nâng cấp, trang bị | Pending |
| Summon System | Gacha, tỷ lệ triệu hồi, pity | Pending |
| Campaign | Bản đồ, màn chơi, boss | Pending |
| Lobby | Giao diện chính kết nối các hệ thống | Pending |
| Save System | `autoload/save_manager.gd`, lưu tiến trình | Pending |
| Android / iOS Build | Đóng gói APK/AAB & chuẩn bị phát hành iOS | Pending |

## Completed Milestones

### Battle 01
- Basic 3v3 text battle prototype verified.

### Battle 02 (Completed & Verified – 2026-12-28)
- **Project Governance & Structure**:
  - Created `AGENTS.md` and `DEVELOPMENT.md`.
  - Created standard folder hierarchy (`assets/`, `scenes/`, `scripts/`, `data/`, `autoload/`).
- **Unit & Data Layer**:
  - `scripts/heroes/unit_data.gd` (`UnitData` Resource: 6 elements, rarities, base stats, PNG texture + facing option).
  - `scripts/battle/unit.gd` + `scenes/battle/unit.tscn` (`BattleUnit`: PNG auto-scaling to 125px, elemental silhouette fallback, `flip_h`, dynamic HP bar, element-tagged damage popups, `set_battle_speed()`, Idle/Attack/Hit/Death Tween animations).
  - `scripts/battle/element_chart.gd` (`ElementChart`: 6-element advantage/disadvantage multipliers & exact damage formula).
  - `scripts/battle/battle_roster.gd` (`BattleRoster`: all 10 canonical heroes + default 5v5 hero/enemy formations + auto-load optional PNGs from `assets/characters/{heroes,enemies}/<id>.png`).
- **5v5 Battle Arena & Manager**:
  - `scenes/battle/battle.tscn` (1280×720 responsive dark-fantasy arena with Eclipse sky, mountain ridge, floor grid, 5v5 `PlayerSlots`/`EnemySlots` markers, `y_sort_enabled` `UnitsContainer`, responsive `TopBar`, `LogPanel`, `ResultOverlay`).
  - `scripts/battle/battle_manager.gd` (`BattleManager`: 5v5 spawning, SPD turn order with deterministic tie-breakers, front-row-first targeting, x1/x2 live speed switching, session-guarded mid-battle restart, Victory/Defeat/Draw resolution).
  - `scripts/main.gd` updated to host `scenes/battle/battle.tscn`.

### QA Verification Log (Godot 4.8 Headless CLI)
- `--headless --import`: PASS (0 errors, global classes `UnitData`, `BattleUnit`, `ElementChart`, `BattleRoster`, `BattleManager` registered).
- `--check-only` on all 6 `.gd` scripts: PASS (0 errors, 0 warnings).
- Automated end-to-end simulation (`qa_battle02.gd`, `--fixed-fps 60`):
  - Verified 5v5 spawning (2 Front + 3 Back per side)
  - Verified Fire vs Nature elemental damage (`188`, `KHAC HE`)
  - Verified live speed toggle `x1` → `x2` propagation to all units
  - Verified mid-battle restart via `CHOI LAI` button without ghost turns or hanging awaits
  - Verified default 5v5 battle outcome: `VICTORY` at Round 10 (3 surviving heroes)
  - Verified `DEFEAT` and `DRAW` (Round 30) branches
  - Result: `QA_ALL_PASSED` (exit code 0).

## Known Housekeeping Notes
- An empty leftover `Main.tscn` exists at the project root (created when the old tab was saved in Godot Editor). Kept untouched pending user confirmation to delete.
- No character PNGs exist yet in `assets/characters/{heroes,enemies}/`; units render color-coded elemental silhouettes until PNGs are added.

## Next Sprint: Battle 03 – Skills, Energy/Rage & Status Effects
1. Design `SkillData` Resource (`scripts/heroes/skill_data.gd`) for Basic, Active, Passive, and Ultimate skills + `data/skills/`.
2. Implement Status Effect system (`scripts/battle/status_effect.gd` / `StatusManager`) supporting Burn, Freeze, Poison, Shield, Heal, Stun, and Rage.
3. Add Energy/Rage gauge per `BattleUnit` + status icon badges on unit nameplate.
4. Integrate Skill execution & Status ticks (start-of-turn / end-of-turn) into `BattleManager` with visual feedback and Battle Log entries.
5. Run automated Godot 4.8 CLI QA suite verifying every status effect and skill path.
