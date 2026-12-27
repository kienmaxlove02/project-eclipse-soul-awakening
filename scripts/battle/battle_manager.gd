class_name BattleManager
extends Control

signal battle_finished(result: String, rounds: int)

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
@onready var replay_button: Button = $UILayer/ResultOverlay/Panel/Content/ReplayButton


func _ready() -> void:
	speed_button.pressed.connect(_on_speed_button_pressed)
	start_button.pressed.connect(start_battle)
	replay_button.pressed.connect(start_battle)
	if auto_start:
		start_battle()
	else:
		setup_teams()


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
			var target := _pick_target(player_units if attacker.is_enemy else enemy_units)
			if target == null:
				break
			await _attack(attacker, target, my_session)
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


func _attack(attacker: BattleUnit, target: BattleUnit, my_session: int) -> void:
	var hit := ElementChart.calculate_damage(
		attacker.atk, target.def, 1.0, attacker.element, target.element
	)
	var damage: int = hit.damage
	var tag: String = hit.tag
	var suffix := "  [%s]" % tag if tag != "" else ""
	_log("%s tan cong %s: -%d HP%s" % [attacker.unit_name, target.unit_name, damage, suffix])
	var on_hit := func() -> void:
		if my_session == _session_id:
			target.take_damage(damage, tag)
	await attacker.play_attack(target.home_position, on_hit)
	if my_session != _session_id:
		return
	if is_instance_valid(target) and not target.is_alive:
		_log("%s da bi ha guc!" % target.unit_name, Color("ffada3"))
		if target.visible:
			await get_tree().create_timer(0.45 / battle_speed).timeout
	else:
		# Allow the hit and HP tweens to settle even after switching x2 to x1 mid-dash.
		await get_tree().create_timer(0.1 / battle_speed).timeout


func _finish(result: String) -> void:
	is_battle_running = false
	start_button.disabled = false
	var survivors := 0
	for hero in player_units:
		if hero.is_alive:
			survivors += 1
	result_title.text = RESULT_TITLES[result]
	result_summary.text = "%d vong   /   %d anh hung con song" % [current_round, survivors]
	_log(result_title.text + "   " + result_summary.text, Color("ffdc93"))
	result_overlay.show()
	battle_finished.emit(result, current_round)


func _on_speed_button_pressed() -> void:
	battle_speed = 2.0 if battle_speed == 1.0 else 1.0
	speed_button.text = "TOC DO: x%d" % int(battle_speed)
	for unit in player_units + enemy_units:
		unit.set_battle_speed(battle_speed)
