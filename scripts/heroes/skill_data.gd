class_name SkillData
extends Resource

enum SkillType { BASIC, ACTIVE, PASSIVE, ULTIMATE }
enum TargetType { SINGLE_ENEMY, FRONT_ROW_ENEMIES, ALL_ENEMIES, LOWEST_HP_ALLY, ALL_ALLIES, SELF }
enum StatusType { NONE, BURN, FREEZE, POISON, SHIELD, HEAL, STUN, RAGE }

@export var id: String = ""
@export var skill_name: String = "Attack"
@export var skill_type: SkillType = SkillType.BASIC
@export var target_type: TargetType = TargetType.SINGLE_ENEMY
@export var damage_multiplier: float = 1.0
## Healing and shields scale with the caster's effective ATK.
@export var heal_multiplier: float = 0.0
@export var shield_multiplier: float = 0.0
@export var status_type: StatusType = StatusType.NONE
@export_range(0.0, 1.0, 0.01) var status_chance: float = 0.0
## Duration in rounds for timed effects.
@export var status_duration: int = 0
## ATK fraction per damage tick, Rage ATK bonus, or starting shield ATK multiplier.
@export var status_power: float = 0.0
@export var start_energy_bonus: int = 0
## Turns between active skill uses.
@export var cooldown: int = 0
@export var description: String = ""
