class_name SkillLibrary
extends RefCounted

const SkillData = preload("res://scripts/heroes/skill_data.gd")

const Kind = SkillData.SkillType
const Target = SkillData.TargetType
const Status = SkillData.StatusType


static func _make_skill(
	kind: SkillData.SkillType, title: String, target: SkillData.TargetType,
	damage: float, status: SkillData.StatusType = Status.NONE,
	rounds: int = 0, power: float = 0.0, chance: float = 1.0
) -> SkillData:
	var skill := SkillData.new()
	skill.skill_name = title
	skill.skill_type = kind
	skill.target_type = target
	skill.damage_multiplier = damage
	skill.status_type = status
	skill.status_duration = rounds
	skill.status_power = power
	skill.status_chance = chance if status != Status.NONE else 0.0
	if kind == Kind.ACTIVE:
		skill.cooldown = 2
	return skill


static func _energy(title: String, bonus: int) -> SkillData:
	var skill := _make_skill(Kind.PASSIVE, title, Target.SELF, 0.0)
	skill.start_energy_bonus = bonus
	skill.description = "Start battle with %d extra Energy." % bonus
	return skill


static func _barrier(title: String, multiplier: float) -> SkillData:
	var skill := _make_skill(Kind.PASSIVE, title, Target.SELF, 0.0, Status.SHIELD)
	# Both fields describe the same starting shield. Apply it once.
	skill.shield_multiplier = multiplier
	skill.status_power = multiplier
	skill.description = "Start battle with a shield worth %d%% of ATK." % roundi(multiplier * 100)
	return skill


static func _rage(title: String, bonus: float) -> SkillData:
	var skill := _make_skill(Kind.PASSIVE, title, Target.SELF, 0.0, Status.RAGE, 2, bonus)
	skill.description = "Gain %d%% ATK for the first two rounds." % roundi(bonus * 100)
	return skill


static func _mend(kind: SkillData.SkillType, title: String, heal: float, shield: float) -> SkillData:
	var target := Target.LOWEST_HP_ALLY if kind == Kind.ACTIVE else Target.ALL_ALLIES
	var skill := _make_skill(kind, title, target, 0.0, Status.HEAL)
	skill.heal_multiplier = heal
	skill.shield_multiplier = shield
	return skill


# Enemy-targeted attacks grant any accompanying Rage or shield to the caster.
static func assign_skills(unit: UnitData) -> void:
	var basic_name: String
	match unit.id:
		"ignis":
			basic_name = "Cinder Strike"
			unit.passive_skill = _rage("Ember Fury", 0.25)
			unit.active_skill = _make_skill(
				Kind.ACTIVE, "Flame Slash", Target.SINGLE_ENEMY, 1.4, Status.BURN, 2, 0.30
			)
			unit.active_skill.description = "Strike one enemy and burn them for two rounds."
			unit.ultimate_skill = _make_skill(
				Kind.ULTIMATE, "Solar Eclipse", Target.FRONT_ROW_ENEMIES, 1.55, Status.BURN, 2, 0.35
			)
			unit.ultimate_skill.description = "Scorch the front row and inflict Burn for two rounds."
		"lunaria":
			basic_name = "Ice Shard"
			unit.passive_skill = _barrier("Ice Barrier", 0.9)
			unit.active_skill = _make_skill(
				Kind.ACTIVE, "Frost Nova", Target.FRONT_ROW_ENEMIES, 1.2, Status.FREEZE, 1, 0.0, 0.45
			)
			unit.active_skill.cooldown = 3
			unit.active_skill.description = "Strike the front row with a 45% chance to freeze each enemy."
			unit.ultimate_skill = _make_skill(
				Kind.ULTIMATE, "Glacial Domain", Target.ALL_ENEMIES, 1.3, Status.FREEZE, 1, 0.0, 0.50
			)
			unit.ultimate_skill.description = "Hit all enemies with a 50% chance to freeze each one."
		"noctis":
			basic_name = "Dusk Blade"
			unit.passive_skill = _energy("Nightstalker", 35)
			unit.active_skill = _make_skill(
				Kind.ACTIVE, "Shadow Fang", Target.SINGLE_ENEMY, 1.5, Status.POISON, 2, 0.30
			)
			unit.active_skill.description = "Poison one enemy for two rounds."
			unit.ultimate_skill = _make_skill(
				Kind.ULTIMATE, "Eclipse Execution", Target.SINGLE_ENEMY, 2.05, Status.RAGE, 2, 0.25
			)
			unit.ultimate_skill.description = "Strike one enemy and gain 25% ATK for two rounds."
		"seraphine":
			basic_name = "Light Bolt"
			unit.passive_skill = _energy("Soul Grace", 35)
			unit.active_skill = _mend(
				Kind.ACTIVE, "Radiant Mend", 1.25, 0.65
			)
			unit.active_skill.description = "Heal and shield the ally with the lowest HP."
			unit.ultimate_skill = _mend(
				Kind.ULTIMATE, "Celestial Sanctuary", 1.05, 0.75
			)
			unit.ultimate_skill.description = "Heal and shield all allies."
		"aegis":
			basic_name = "Shield Bash"
			unit.passive_skill = _barrier("Iron Vow", 1.1)
			unit.active_skill = _make_skill(
				Kind.ACTIVE, "Bastion Slam", Target.SINGLE_ENEMY, 1.2, Status.STUN, 1, 0.0, 0.45
			)
			unit.active_skill.shield_multiplier = 0.85
			unit.active_skill.description = "Shield yourself and strike one enemy with a 45% chance to stun."
			unit.ultimate_skill = _make_skill(
				Kind.ULTIMATE, "Aegis Fortress", Target.ALL_ALLIES, 0.0, Status.SHIELD
			)
			unit.ultimate_skill.shield_multiplier = 1.15
			unit.ultimate_skill.description = "Shield all allies for 115% of your ATK."
		"verdant":
			basic_name = "Thorn Lash"
			unit.passive_skill = _energy("Early Spring", 25)
			unit.active_skill = _mend(
				Kind.ACTIVE, "Budding Life", 1.85, 0.30
			)
			unit.active_skill.description = "Restore HP and grant a small shield to the ally with the lowest HP."
			unit.ultimate_skill = _mend(
				Kind.ULTIMATE, "Forest Renewal", 1.55, 0.40
			)
			unit.ultimate_skill.description = "Restore HP and grant a protective bark shield to all allies."
		"raiden":
			basic_name = "Spark Fist"
			unit.passive_skill = _rage("Overcharge", 0.20)
			unit.active_skill = _make_skill(
				Kind.ACTIVE, "Thunderbreak", Target.SINGLE_ENEMY, 1.55, Status.STUN, 1, 0.0, 0.50
			)
			unit.active_skill.description = "Strike one enemy with a 50% chance to stun."
			unit.ultimate_skill = _make_skill(
				Kind.ULTIMATE, "Storm Circuit", Target.ALL_ENEMIES, 1.25, Status.STUN, 1, 0.0, 0.30
			)
			unit.ultimate_skill.description = "Shock all enemies with a 30% chance to stun each one."
		"sylva":
			basic_name = "Briar Arrow"
			unit.passive_skill = _energy("Keen Sight", 20)
			unit.active_skill = _make_skill(
				Kind.ACTIVE, "Venom Tip", Target.SINGLE_ENEMY, 1.35, Status.POISON, 2, 0.30
			)
			unit.active_skill.description = "Pierce one enemy and poison them for two rounds."
			unit.ultimate_skill = _make_skill(
				Kind.ULTIMATE, "Briar Volley", Target.FRONT_ROW_ENEMIES, 1.55, Status.POISON, 2, 0.25
			)
			unit.ultimate_skill.description = "Rain poisoned arrows on the front row."
		"morvath":
			basic_name = "Void Bolt"
			unit.passive_skill = _barrier("Void Mantle", 0.75)
			unit.active_skill = _make_skill(
				Kind.ACTIVE, "Blight Wave", Target.FRONT_ROW_ENEMIES, 1.15, Status.POISON, 2, 0.22
			)
			unit.active_skill.cooldown = 3
			unit.active_skill.description = "Poison the front row for two rounds."
			unit.ultimate_skill = _make_skill(
				Kind.ULTIMATE, "Abyssal Collapse", Target.ALL_ENEMIES, 1.35, Status.STUN, 1, 0.0, 0.25
			)
			unit.ultimate_skill.description = "Crush all enemies with a 25% chance to stun each one."
		"kael":
			basic_name = "Coal Cut"
			unit.passive_skill = _rage("Hot Blood", 0.15)
			unit.active_skill = _make_skill(
				Kind.ACTIVE, "Flare Cut", Target.SINGLE_ENEMY, 1.3, Status.BURN, 2, 0.20
			)
			unit.active_skill.description = "Burn one enemy for two rounds."
			unit.ultimate_skill = _make_skill(
				Kind.ULTIMATE, "Blazing Rush", Target.SINGLE_ENEMY, 1.85, Status.BURN, 2, 0.25
			)
			unit.ultimate_skill.description = "Charge one enemy and inflict Burn for two rounds."
		"dark_knight":
			basic_name = "Blacksteel Cut"
			unit.passive_skill = _barrier("Obsidian Plate", 1.0)
			unit.active_skill = _make_skill(
				Kind.ACTIVE, "Dread Bash", Target.SINGLE_ENEMY, 1.2, Status.STUN, 1, 0.0, 0.40
			)
			unit.active_skill.description = "Strike one enemy with a 40% chance to stun."
			unit.ultimate_skill = _make_skill(
				Kind.ULTIMATE, "Midnight Rampart", Target.ALL_ALLIES, 0.0, Status.SHIELD
			)
			unit.ultimate_skill.shield_multiplier = 1.0
			unit.ultimate_skill.description = "Shield all allies for 100% of your ATK."
		"flame_golem":
			basic_name = "Lava Fist"
			unit.passive_skill = _rage("Molten Core", 0.20)
			unit.active_skill = _make_skill(
				Kind.ACTIVE, "Magma Crush", Target.SINGLE_ENEMY, 1.35, Status.BURN, 2, 0.25
			)
			unit.active_skill.description = "Ignite one enemy for two rounds."
			unit.ultimate_skill = _make_skill(
				Kind.ULTIMATE, "Eruption", Target.FRONT_ROW_ENEMIES, 1.45, Status.BURN, 2, 0.30
			)
			unit.ultimate_skill.description = "Burn the front row for two rounds."
		"dark_wolf":
			basic_name = "Rending Bite"
			unit.passive_skill = _energy("Blood Scent", 20)
			unit.active_skill = _make_skill(
				Kind.ACTIVE, "Toxic Fang", Target.SINGLE_ENEMY, 1.35, Status.POISON, 2, 0.25
			)
			unit.active_skill.description = "Bite one enemy and poison them for two rounds."
			unit.ultimate_skill = _make_skill(
				Kind.ULTIMATE, "Night Hunt", Target.SINGLE_ENEMY, 1.8, Status.POISON, 2, 0.30
			)
			unit.ultimate_skill.description = "Maul one enemy and inflict Poison for two rounds."
		"shadow_mage":
			basic_name = "Umbral Bolt"
			unit.passive_skill = _energy("Dark Ritual", 20)
			unit.active_skill = _make_skill(
				Kind.ACTIVE, "Toxic Mist", Target.ALL_ENEMIES, 0.85, Status.POISON, 2, 0.15, 0.55
			)
			unit.active_skill.cooldown = 3
			unit.active_skill.description = "Strike all enemies with a 55% chance to poison each one."
			unit.ultimate_skill = _make_skill(
				Kind.ULTIMATE, "Black Plague", Target.ALL_ENEMIES, 1.1, Status.POISON, 2, 0.20
			)
			unit.ultimate_skill.description = "Deal Dark damage and poison all enemies for two rounds."
		"frost_archer":
			basic_name = "Snow Arrow"
			unit.passive_skill = _barrier("Frost Veil", 0.65)
			unit.active_skill = _make_skill(
				Kind.ACTIVE, "Icebound Shot", Target.SINGLE_ENEMY, 1.35, Status.FREEZE, 1, 0.0, 0.50
			)
			unit.active_skill.description = "Shoot one enemy with a 50% chance to freeze."
			unit.ultimate_skill = _make_skill(
				Kind.ULTIMATE, "Hailstorm", Target.FRONT_ROW_ENEMIES, 1.4, Status.FREEZE, 1, 0.0, 0.40
			)
			unit.ultimate_skill.description = "Barrage the front row with a 40% chance to freeze each enemy."
		_:
			basic_name = "Attack"
			unit.passive_skill = _energy("Readiness", 15)
			unit.active_skill = _make_skill(
				Kind.ACTIVE, "Power Strike", Target.SINGLE_ENEMY, 1.3
			)
			unit.active_skill.description = "Deliver a heavy strike to one enemy."
			unit.ultimate_skill = _make_skill(
				Kind.ULTIMATE, "Finishing Blow", Target.SINGLE_ENEMY, 1.8
			)
			unit.ultimate_skill.description = "Deliver a powerful finishing strike to one enemy."

	unit.basic_skill = _make_skill(Kind.BASIC, basic_name, Target.SINGLE_ENEMY, 1.0)
	unit.basic_skill.description = "Attack one enemy for 100% of ATK."
	unit.basic_skill.id = unit.id + "_basic"
	unit.active_skill.id = unit.id + "_active"
	unit.passive_skill.id = unit.id + "_passive"
	unit.ultimate_skill.id = unit.id + "_ultimate"
