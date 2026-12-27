# AGENTS.md – PROJECT ECLIPSE: SOUL AWAKENING

## Project Overview
- **Title**: PROJECT ECLIPSE: SOUL AWAKENING
- **Genre**: Anime 2D Fantasy Idle RPG / Hero Collector / Auto Turn-Based 5v5
- **Engine**: Godot 4.8 (GDScript, GL Compatibility, 1280×720 Landscape `canvas_items` / `expand`)
- **Target Platforms**: Android (primary), iOS (future), developed on Windows

## Strict Coding & Architecture Rules
1. **Godot 4.x GDScript only** — never use Godot 3 APIs (`yield`, `Tween` node, `KinematicBody2D`, `OS.window_size`, etc.). Use `await`, `create_tween()`, typed GDScript, and `@onready` / `@export`.
2. **Indentation**: Use **Tabs** consistently in all `.gd` files. Never mix spaces and tabs.
3. **Modular architecture**: Do not cram everything into a single script. Follow the project folder layout:
   - `assets/characters/{heroes,enemies}/`, `assets/{backgrounds,effects,icons,audio}/`
   - `scenes/{main,lobby,battle,heroes,summon}/`
   - `scripts/{battle,heroes,summon,ui}/`
   - `data/{heroes,skills,enemies}/`
   - `autoload/`
4. **Preserve canonical lore & names**:
   - **6 Elements**: `FIRE`, `ICE`, `NATURE`, `LIGHTNING`, `LIGHT`, `DARK`
     - Fire > Nature (`1.25x`), Nature > Ice (`1.25x`), Ice > Fire (`1.25x`)
     - Lightning > Ice (`1.25x`)
     - Light ↔ Dark mutually counter (`1.25x` each way)
     - Disadvantage (Fire vs Ice, Nature vs Fire, Ice vs Nature): `0.85x`
   - **10 Initial Heroes**:
     - Ignis (Fire, Fighter, SSR)
     - Lunaria (Ice, Mage / Control, SSR)
     - Noctis (Dark, Assassin, SSR)
     - Seraphine (Light, Support, SSR)
     - Verdant (Nature, Healer, SR)
     - Raiden (Lightning, Fighter, SSR)
     - Aegis (Light, Tank, SR)
     - Sylva (Nature, Ranged, SR)
     - Morvath (Dark, Mage, SSR)
     - Kael (Fire, Fighter, R)
5. **Damage Formula**:
   - `Damage = round(ATK * SkillMultiplier * 100.0 / (100.0 + DEF) * ElementMultiplier)` (minimum `1`).
6. **Scene Integrity**:
   - All `.tscn` files must be valid Godot 4 `format=3` scenes with matching node paths and properly connected scripts.
   - Never break existing `UnitData` (`scripts/heroes/unit_data.gd`) or `BattleUnit` (`scripts/battle/unit.gd`) public APIs unless coordinated.
7. **Safety**:
   - Do not delete user assets or modify files outside `C:\Users\kiend\Documents\eclipse`.
   - Do not use placeholder/stub functions that fail at runtime.
