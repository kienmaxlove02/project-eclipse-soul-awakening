class_name BattleManager
extends Control

signal battle_finished(result: String, rounds: int)

const Kind = SkillData.SkillType
const Target = SkillData.TargetType
const Status = SkillData.StatusType
const MAX_ROUNDS := 30
const SLOT_NAMES := ["Front1", "Front2", "Back1", "Back2", "Back3"]
const RESULT_TITLES := {"VICTORY": "CHIEN THANG!", "DEFEAT": "THAT BAI!", "DRAW": "HOA!"}

@export var unit_scene: PackedScene = preload("res://scenes/battle/unit.tscn")
@export var auto_start: bool = false

var player_units: Array[BattleUnit] = []
var enemy_units: Array[BattleUnit] = []
var battle_speed: float = 1.0
var is_battle_running: bool = false
var current_round: int = 0
var _session_id: int = 0
var stage_id: int = 1
var _reward_granted: bool = false

@onready var resonance_label: Label = $ArenaBackground/ResonanceLabel
@onready var player_slots: Node2D = $PlayerSlots
@onready var enemy_slots: Node2D = $EnemySlots
@onready var units_container: Node2D = $UnitsContainer
@onready var round_label: Label = $UILayer/TopBar/RoundLabel
@onready var speed_button: Button = $UILayer/TopBar/SpeedButton
@onready var start_button: Button = $UILayer/TopBar/StartButton
@onready var battle_log: RichTextLabel = $UILayer/LogPanel/BattleLog
@onready var result_overlay: ColorRect = $UILayer/ResultOverlay
@onready var result_title: Label = $UILayer/ResultOverlay/Panel/Content/ResultTitle
@onready var result_summary: Label = $UILayer/ResultOverlay/Panel/Content/ResultSummary
@onready var reward_label: Label = %RewardLabel
@onready var next_stage_button: Button = %NextStageButton
@onready var replay_button: Button = %ReplayButton


func configure_stage(p_stage_id: int) -> void:
	stage_id = clampi(p_stage_id, 1, 7)
	if is_instance_valid(GameManager):
		GameManager.active_stage_id = stage_id


func _ready() -> void:
	if is_instance_valid(GameManager):
		%BackButton.pressed.connect(GameManager.navigate_to.bind("campaign"))
		%CampaignButton.pressed.connect(GameManager.navigate_to.bind("campaign"))
	else:
		%BackButton.hide()
		%CampaignButton.hide()
	next_stage_button.pressed.connect(_next_stage)
	speed_button.pressed.connect(_on_speed_button_pressed)
	start_button.pressed.connect(start_battle)
	replay_button.pressed.connect(start_battle)
	if auto_start:
		start_battle()
	else:
		setup_teams()
	_load_remote_backdrop()


func _load_remote_backdrop() -> void:
	var bg := get_node_or_null("ArenaBackground")
	if bg == null or not is_instance_valid(RemoteArt):
		return
	var remote_rect := TextureRect.new()
	remote_rect.name = "RemoteBackdrop"
	remote_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	remote_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	remote_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	remote_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	remote_rect.modulate = Color(1.0, 1.0, 1.0, 0.35)
	remote_rect.visible = false
	bg.add_child(remote_rect)
	bg.move_child(remote_rect, 2)
	RemoteArt.apply_to_texture_rect("battle_bg", remote_rect, 1280)


func _next_stage() -> void:
	if next_stage_button.is_visible_in_tree() and GameManager.is_stage_unlocked(stage_id + 1):
		configure_stage(stage_id + 1)
		start_battle()


func _exit_tree() -> void:
	_session_id += 1
	is_battle_running = false


func setup_teams() -> void:
	# Invalidate pending turns even when setup is requested without a new battle.
	_session_id += 1
	is_battle_running = false
	current_round = 0
	for child in units_container.get_children():
		units_container.remove_child(child)
		child.queue_free()
	player_units.clear()
	enemy_units.clear()
	_reward_granted = false
	reward_label.text = ""
	next_stage_button.hide()
	if is_instance_valid(GameManager):
		var stage := GameManager.get_campaign_stages()[stage_id - 1]
		$UILayer/TopBar/Title.text = "%s - 5V5" % stage.name
		_spawn_team(GameManager.get_player_battle_team(), player_slots, player_units, false)
		_spawn_team(GameManager.build_stage_enemy_team(stage_id), enemy_slots, enemy_units, true)
	else:
		_spawn_team(BattleRoster.get_default_player_team(), player_slots, player_units, false)
		_spawn_team(BattleRoster.get_default_enemy_team(), enemy_slots, enemy_units, true)

	round_label.text = "SAN SANG (5v5)"
	start_button.disabled = false
	start_button.text = "BAT DAU"
	result_overlay.hide()
	battle_log.clear()
	_log("CHAO MUNG DEN DAU TRUONG ECLIPSE", Color("ffdc93"))
	_log("ANH HUNG    " + _roster_names(player_units), Color("9cdfff"))
	_log("DOI THU        " + _roster_names(enemy_units), Color("ffada3"))
	_apply_resonance()
	_apply_passives(player_units)
	_apply_passives(enemy_units)


func _apply_resonance() -> void:
	resonance_label.text = ""
	var counts: Dictionary[UnitData.Element, int] = {}
	var hp_bonus := 0.0
	for hero in player_units:
		counts[hero.element] = counts.get(hero.element, 0) + 1
		if counts[hero.element] >= 2:
			hp_bonus = 0.10
			resonance_label.text = "%s Resonance (+10%% HP, +10%% ATK, +15 Energy)" % UnitData.get_element_name(hero.element)
			break
	if counts.size() >= 4 and resonance_label.text.is_empty():
		resonance_label.text = "Prismatic Harmony (+10% ATK, +15 Energy)"
	if resonance_label.text.is_empty():
		return
	for hero in player_units:
		hero.apply_resonance_bonus(hp_bonus, 0.10, 15)
	_log("Soul Resonance: " + resonance_label.text, Color("ffdc93"))


func _apply_passives(team: Array[BattleUnit]) -> void:
	for unit in team:
		var passive := unit.unit_data.passive_skill
		if passive == null:
			continue
		if passive.start_energy_bonus > 0:
			unit.add_energy(passive.start_energy_bonus)
		_apply_buffs(unit, unit, passive, unit.get_effective_atk())


func _spawn_team(
	roster: Array[UnitData], slots: Node2D, team: Array[BattleUnit], enemy_side: bool
) -> void:
	for i in range(roster.size()):
		var marker := slots.get_node(SLOT_NAMES[i]) as Marker2D
		var unit := unit_scene.instantiate() as BattleUnit
		units_container.add_child(unit)
		unit.setup(roster[i], enemy_side, i < 2, marker.position)
		unit.set_battle_speed(battle_speed)
		# Keep nameplates beside the bodies in the tightly spaced rows.
		unit.scale = Vector2.ONE * 0.82
		var label_x := 115.0 if unit.is_front_row != enemy_side else -115.0
		unit.name_label.position = Vector2(label_x - 70.0, -85.0)
		unit.hp_bar.position = Vector2(label_x - 52.0, -59.0)
		unit.energy_bar.position = unit.hp_bar.position + Vector2(0.0, unit.hp_bar.size.y + 2.0)
		unit.status_row.position = unit.energy_bar.position + Vector2(-6.0, unit.energy_bar.size.y + 2.0)
		team.append(unit)


func _roster_names(team: Array[BattleUnit]) -> String:
	var names := PackedStringArray()
	for unit in team:
		names.append(unit.unit_name)
	return "  /  ".join(names)


func _log(line: String, color: Color = Color("dce4fa")) -> void:
	battle_log.push_color(color)
	battle_log.add_text(line + "\n")
	battle_log.pop()


func start_battle() -> void:
	setup_teams()
	var my_session := _session_id
	is_battle_running = true
	start_button.disabled = false
	start_button.text = "CHOI LAI"

	for round_number in range(1, MAX_ROUNDS + 1):
		current_round = round_number
		round_label.text = "ROUND %d / %d" % [current_round, MAX_ROUNDS]
		_log(round_label.text, Color("ffdc93"))
		for attacker in _turn_order():
			if my_session != _session_id:
				return
			if not attacker.is_alive:
				continue
			var tick := await attacker.process_start_of_turn_statuses()
			if my_session != _session_id:
				return
			for line in tick.dot_logs:
				_log(line)
			if not attacker.is_alive:
				_log("%s da bi ha guc!" % attacker.unit_name, Color("ffada3"))
				if not _has_alive(player_units) or not _has_alive(enemy_units):
					break
				continue
			if tick.skip_turn:
				var reason := Status.FREEZE if tick.skip_reason == StatusEffect.get_status_name(Status.FREEZE) else Status.STUN
				_log("%s bi %s - mat luot!" % [attacker.unit_name, tick.skip_reason], StatusEffect.get_status_color(reason))
				await get_tree().create_timer(0.25 / battle_speed).timeout
				if my_session != _session_id:
					return
				continue
			var skill := _choose_skill(attacker)
			if skill == null:
				continue
			await _execute_skill(attacker, skill, my_session)
			if my_session != _session_id:
				return
			if not _has_alive(player_units) or not _has_alive(enemy_units):
				break
		if not _has_alive(enemy_units):
			_finish("VICTORY")
			return
		if not _has_alive(player_units):
			_finish("DEFEAT")
			return
	_finish("DRAW")


func _turn_order() -> Array[BattleUnit]:
	var order: Array[BattleUnit] = []
	for unit in player_units + enemy_units:
		if unit.is_alive:
			order.append(unit)
	order.sort_custom(_acts_before)
	return order


func _acts_before(a: BattleUnit, b: BattleUnit) -> bool:
	if a.spd != b.spd:
		return a.spd > b.spd
	if a.is_enemy != b.is_enemy:
		return not a.is_enemy
	var team := enemy_units if a.is_enemy else player_units
	return team.find(a) < team.find(b)


func _pick_target(defenders: Array[BattleUnit]) -> BattleUnit:
	var back: BattleUnit = null
	for unit in defenders:
		if unit.is_alive:
			if unit.is_front_row:
				return unit
			if back == null:
				back = unit
	return back


func _has_alive(team: Array[BattleUnit]) -> bool:
	return _pick_target(team) != null


func _choose_skill(attacker: BattleUnit) -> SkillData:
	var data := attacker.unit_data
	if attacker.current_energy >= attacker.max_energy and data.ultimate_skill != null:
		return data.ultimate_skill
	if attacker.active_cooldown <= 0 and data.active_skill != null:
		return data.active_skill
	return data.basic_skill


func _resolve_targets(attacker: BattleUnit, skill: SkillData) -> Array[BattleUnit]:
	var allies := enemy_units if attacker.is_enemy else player_units
	var enemies := player_units if attacker.is_enemy else enemy_units
	var targets: Array[BattleUnit] = []
	match skill.target_type:
		Target.SINGLE_ENEMY:
			var defender := _pick_target(enemies)
			if defender:
				targets.append(defender)
		Target.FRONT_ROW_ENEMIES, Target.ALL_ENEMIES:
			var first := _pick_target(enemies)
			if first:
				for enemy in enemies:
					if enemy.is_alive and (skill.target_type == Target.ALL_ENEMIES or enemy.is_front_row == first.is_front_row):
						targets.append(enemy)
		Target.LOWEST_HP_ALLY:
			var lowest := INF
			for ally in allies:
				if ally.is_alive:
					var ratio := float(ally.current_hp) / float(ally.max_hp)
					if ratio < lowest:
						lowest = ratio
						targets.assign([ally])
		Target.ALL_ALLIES:
			for ally in allies:
				if ally.is_alive:
					targets.append(ally)
		Target.SELF:
			targets.append(attacker)
	return targets


func _execute_skill(attacker: BattleUnit, skill: SkillData, my_session: int) -> void:
	var targets := _resolve_targets(attacker, skill)
	if targets.is_empty():
		return
	var is_ult := skill.skill_type == Kind.ULTIMATE
	match skill.skill_type:
		Kind.ULTIMATE:
			attacker.consume_energy()
		Kind.ACTIVE:
			attacker.active_cooldown = skill.cooldown
			attacker.add_energy(25)
		Kind.BASIC:
			attacker.active_cooldown = maxi(attacker.active_cooldown - 1, 0)
			attacker.add_energy(25)
	if is_ult or skill.skill_type == Kind.ACTIVE:
		AudioManager.play_skill(is_ult)
		attacker.play_skill_callout(skill.skill_name, is_ult)
	else:
		AudioManager.play_attack()
	_log("%s dung %s" % [attacker.unit_name, skill.skill_name], Color.GOLD if is_ult else Color("9cdfff"))
	var on_impact := func() -> void:
		if my_session == _session_id:
			_apply_skill(attacker, skill, targets)
	if skill.target_type == Target.SINGLE_ENEMY and skill.damage_multiplier > 0.0:
		await attacker.play_attack(targets[0].home_position, on_impact)
	else:
		await attacker.play_cast(is_ult, on_impact)
	if my_session != _session_id:
		return
	var any_dying := false
	for target in targets:
		if is_instance_valid(target) and not target.is_alive and target.visible:
			any_dying = true
			break
	if any_dying:
		await get_tree().create_timer(0.45 / battle_speed).timeout
		if my_session != _session_id:
			return
	await get_tree().create_timer(0.1 / battle_speed).timeout


func _apply_skill(attacker: BattleUnit, skill: SkillData, targets: Array[BattleUnit]) -> void:
	var power := attacker.get_effective_atk()
	var offensive := skill.target_type in [Target.SINGLE_ENEMY, Target.FRONT_ROW_ENEMIES, Target.ALL_ENEMIES]
	if offensive and skill.damage_multiplier > 0.0:
		AudioManager.play_hit()
	elif not offensive and skill.heal_multiplier > 0.0:
		AudioManager.play_heal()
	for target in targets:
		if not offensive:
			if skill.heal_multiplier > 0.0:
				var restored := target.heal(maxi(roundi(power * skill.heal_multiplier), 1))
				_log("%s +%d HP" % [target.unit_name, restored], StatusEffect.get_status_color(Status.HEAL))
			_apply_buffs(attacker, target, skill, power)
			continue
		if skill.damage_multiplier > 0.0:
			var hit := ElementChart.calculate_damage(
				power, target.def, skill.damage_multiplier, attacker.element, target.element
			)
			var hp_before := target.current_hp
			var shield_before := target.shield
			# Damage commits immediately. Hit animations run concurrently across the row.
			target.take_damage(hit.damage, hit.tag)
			var suffix := " [%s]" % hit.tag if hit.tag != "" else ""
			if shield_before > 0:
				suffix += " (-%d SHD)" % (shield_before - target.shield)
			_log("%s: -%d HP%s" % [target.unit_name, hp_before - target.current_hp, suffix])
		if not target.is_alive:
			_log("%s da bi ha guc!" % target.unit_name, Color("ffada3"))
		elif StatusEffect.is_dot(skill.status_type) or StatusEffect.is_crowd_control(skill.status_type):
			if skill.status_duration > 0 and randf() <= skill.status_chance:
				target.apply_status(StatusEffect.new(
					skill.status_type, skill.status_duration, skill.status_power, power, attacker.unit_name
				))
				_log("%s dinh %s (%d vong)" % [target.unit_name, StatusEffect.get_status_name(skill.status_type), skill.status_duration], StatusEffect.get_status_color(skill.status_type))
	if offensive:
		# Enemy attacks grant the caster's bonus once, regardless of target count.
		_apply_buffs(attacker, attacker, skill, power)


func _apply_buffs(caster: BattleUnit, recipient: BattleUnit, skill: SkillData, power: int) -> void:
	if skill.shield_multiplier > 0.0:
		var amount := maxi(roundi(power * skill.shield_multiplier), 1)
		recipient.add_shield(amount)
		_log("%s +%d SHD" % [recipient.unit_name, amount], Color.CYAN)
	if skill.status_type == Status.RAGE and skill.status_duration > 0:
		recipient.apply_status(StatusEffect.new(
			Status.RAGE, skill.status_duration, skill.status_power, caster.atk, caster.unit_name
		))


func _finish(result: String) -> void:
	if result == "VICTORY":
		AudioManager.play_victory()
	elif result == "DEFEAT":
		AudioManager.play_defeat()
	is_battle_running = false
	start_button.disabled = false
	var survivors := 0
	for hero in player_units:
		if hero.is_alive:
			survivors += 1
	result_title.text = RESULT_TITLES[result]
	result_summary.text = "%d vong   /   %d anh hung con song" % [current_round, survivors]
	_log(result_title.text + "   " + result_summary.text, Color("ffdc93"))
	if result == "VICTORY" and not _reward_granted and is_instance_valid(GameManager):
		_reward_granted = true
		var reward := GameManager.complete_campaign_stage(stage_id)
		if not reward.is_empty():
			reward_label.text = "+%d Gold     +%d Crystals     +%d Tickets" % [
				reward.gold, reward.crystals, reward.tickets,
			]
			if reward.first_clear:
				reward_label.text += "\nManh Soul Core: %s" % reward.shard_name
			_log(reward_label.text, Color("ffdc93"))
	next_stage_button.visible = result == "VICTORY" and stage_id < 7 \
		and is_instance_valid(GameManager) and GameManager.is_stage_unlocked(stage_id + 1)
	result_overlay.show()
	battle_finished.emit(result, current_round)


func _on_speed_button_pressed() -> void:
	AudioManager.play_click()
	battle_speed = 2.0 if battle_speed == 1.0 else 1.0
	speed_button.text = "TOC DO: x%d" % int(battle_speed)
	for unit in player_units + enemy_units:
		unit.set_battle_speed(battle_speed)
