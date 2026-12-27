class_name BattleUnit
extends Node2D

signal hp_changed(current_hp: int, max_hp: int)
signal unit_died(unit: BattleUnit)

@export var unit_data: UnitData
@export var is_enemy: bool = false
@export var is_front_row: bool = true
@export var target_sprite_height: float = 125.0

var unit_name: String = "Ignis"
var element: UnitData.Element = UnitData.Element.FIRE
var role: String = "Fighter"
var max_hp: int = 1200
var current_hp: int = 1200
var atk: int = 300
var def: int = 100
var spd: int = 110
var is_alive: bool = true
var home_position: Vector2 = Vector2.ZERO
var battle_speed: float = 1.0

const Status = SkillData.StatusType
static var _badge_styles: Dictionary = {}

var max_energy: int = 100
var current_energy: int = 0
var shield: int = 0
var active_cooldown: int = 0
var statuses: Array[StatusEffect] = []
var atk_bonus_pct: float = 0.0
var hp_bonus_pct: float = 0.0

var _animations: Array[Tween] = []
var _energy_tween: Tween
var _hp_tween: Tween
var _idle_tween: Tween
var _hp_fill_style: StyleBoxFlat
var _standalone_test_mode: bool = false

@onready var shadow: Polygon2D = $Shadow
@onready var visual_root: Node2D = $VisualRoot
@onready var placeholder_body: Polygon2D = $VisualRoot/PlaceholderBody
@onready var sprite: Sprite2D = $VisualRoot/Sprite2D
@onready var name_label: Label = $NameLabel
@onready var hp_bar: ProgressBar = $HPBar
@onready var energy_bar: ProgressBar = $EnergyBar
@onready var status_row: HBoxContainer = $StatusRow
@onready var hp_label: Label = $HPBar/HPLabel


func _ready() -> void:
	_setup_hp_bar_style()

	if unit_data != null:
		setup(unit_data, is_enemy, is_front_row, position)
	else:
		# Khoi tao mac dinh khi mo chay thu rieng scene Unit (F6)
		var fallback := UnitData.new()
		setup(fallback, is_enemy, is_front_row, position)

	# Neu dang chay rieng Unit.tscn (F6), dat vao giua man hinh de test animation
	if get_parent() == get_tree().root:
		_standalone_test_mode = true
		home_position = Vector2(640.0, 430.0)
		position = home_position
		_spawn_test_hint()


func _unhandled_input(event: InputEvent) -> void:
	if not _standalone_test_mode:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				if is_alive:
					play_attack(home_position + Vector2(220.0, 0.0), func(): pass)
			KEY_H:
				if is_alive:
					take_damage(250)
			KEY_K:
				if is_alive:
					take_damage(current_hp)
			KEY_R:
				reset_unit()


func setup(data: UnitData, enemy_side: bool, front_row: bool, spawn_pos: Vector2) -> void:
	unit_data = data
	is_enemy = enemy_side
	is_front_row = front_row
	home_position = spawn_pos
	position = spawn_pos

	unit_name = data.unit_name
	element = data.element
	role = data.role
	max_hp = data.max_hp
	current_hp = max_hp
	atk = data.atk
	def = data.def
	spd = data.spd
	is_alive = true
	max_energy = 100
	current_energy = 0
	shield = 0
	active_cooldown = 0
	statuses.clear()
	atk_bonus_pct = 0.0
	hp_bonus_pct = 0.0
	for animation in _animations:
		animation.kill()
	_animations.clear()
	for child in get_children():
		if child.has_meta("battle_popup"):
			child.queue_free()
	z_index = 0
	energy_bar.max_value = max_energy
	energy_bar.value = current_energy
	_refresh_status_row()

	visible = true
	modulate = Color.WHITE
	visual_root.position = Vector2.ZERO
	visual_root.rotation = 0.0
	visual_root.scale = Vector2.ONE
	visual_root.modulate = Color.WHITE

	_apply_visuals(data)
	_update_labels_and_hp(false)
	play_idle()


func reset_unit() -> void:
	if unit_data != null:
		setup(unit_data, is_enemy, is_front_row, home_position)


func _apply_visuals(data: UnitData) -> void:
	var el_color := UnitData.get_element_color(data.element)
	var should_flip := (not is_enemy) if data.art_faces_left else is_enemy

	if data.sprite_texture != null:
		sprite.texture = data.sprite_texture
		sprite.visible = true
		sprite.flip_h = should_flip
		placeholder_body.visible = false

		var tex_size := data.sprite_texture.get_size()
		if tex_size.y > 0.0:
			var s := target_sprite_height / tex_size.y
			sprite.scale = Vector2(s, s)
			# Can chan nhan vat dung ngay tren bong do (y = 0)
			sprite.position = Vector2(0.0, -target_sprite_height * 0.5)
	else:
		sprite.texture = null
		sprite.visible = false
		placeholder_body.visible = true
		placeholder_body.color = el_color
		placeholder_body.scale = Vector2(-1.0 if is_enemy else 1.0, 1.0)

	name_label.add_theme_color_override("font_color", el_color.lerp(Color.WHITE, 0.35))


func _setup_hp_bar_style() -> void:
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.10, 0.11, 0.15, 0.92)
	bg_style.border_color = Color(0.32, 0.35, 0.45, 0.9)
	bg_style.set_border_width_all(1)
	bg_style.set_corner_radius_all(4)
	hp_bar.add_theme_stylebox_override("background", bg_style)

	_hp_fill_style = StyleBoxFlat.new()
	_hp_fill_style.bg_color = Color(0.24, 0.82, 0.42)
	_hp_fill_style.set_corner_radius_all(3)
	hp_bar.add_theme_stylebox_override("fill", _hp_fill_style)


func _update_labels_and_hp(animate: bool = true) -> void:
	name_label.text = unit_name
	hp_bar.max_value = max_hp
	_update_hp_text()
	if _hp_tween:
		_hp_tween.kill()

	var ratio := float(current_hp) / float(maxi(max_hp, 1))
	if ratio > 0.5:
		_hp_fill_style.bg_color = Color(0.24, 0.82, 0.42)
	elif ratio > 0.25:
		_hp_fill_style.bg_color = Color(0.95, 0.72, 0.18)
	else:
		_hp_fill_style.bg_color = Color(0.92, 0.24, 0.24)

	if animate:
		_hp_tween = _animate()
		_hp_tween.tween_property(hp_bar, "value", float(current_hp), 0.2)
	else:
		hp_bar.value = float(current_hp)


func _update_hp_text() -> void:
	if shield > 0:
		hp_label.text = "%d (+%d)" % [current_hp, shield]
	else:
		hp_label.text = "%d / %d" % [current_hp, max_hp]


func _animate() -> Tween:
	# Keep live speed changes synchronized without restarting a cast or dash.
	for i in range(_animations.size() - 1, -1, -1):
		if not _animations[i].is_valid():
			_animations.remove_at(i)
	var tween := create_tween().set_speed_scale(battle_speed)
	_animations.append(tween)
	return tween


func set_battle_speed(speed: float) -> void:
	battle_speed = maxf(speed, 0.5)
	for animation in _animations:
		if animation.is_valid():
			animation.set_speed_scale(battle_speed)


func play_idle() -> void:
	_stop_idle()
	if not is_alive:
		return

	_idle_tween = _animate().set_loops()
	var half_cycle := 0.9
	_idle_tween.tween_property(visual_root, "scale", Vector2(1.03, 0.97), half_cycle)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_idle_tween.tween_property(visual_root, "scale", Vector2(0.98, 1.03), half_cycle)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _stop_idle() -> void:
	if _idle_tween != null and _idle_tween.is_valid():
		_idle_tween.kill()
	_idle_tween = null
	visual_root.scale = Vector2.ONE


func play_attack(target_pos: Vector2, on_hit: Callable) -> void:
	if not is_alive:
		return

	_stop_idle()
	var original_z := z_index
	z_index = 20

	# Dung ngay truoc mat muc tieu (lech 75px ve phia minh)
	var approach_offset := Vector2(75.0, 0.0) if is_enemy else Vector2(-75.0, 0.0)
	var strike_pos := target_pos + approach_offset

	var dash_time := 0.22
	var strike_time := 0.10
	var return_time := 0.22
	var lean_angle := -0.14 if is_enemy else 0.14

	var tween := _animate()
	# 1. Lao ve phia muc tieu
	tween.tween_property(self, "position", strike_pos, dash_time)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# 2. Vung don danh + kich hoat sat thuong
	tween.tween_property(visual_root, "rotation", lean_angle, strike_time)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func():
		if on_hit.is_valid():
			on_hit.call()
	)
	tween.tween_property(visual_root, "rotation", 0.0, strike_time)
	# 3. Quay ve vi tri ban dau
	tween.tween_property(self, "position", home_position, return_time)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

	await tween.finished
	z_index = original_z
	if is_alive:
		play_idle()


func apply_resonance_bonus(hp_pct: float, atk_pct: float, start_energy: int) -> void:
	hp_bonus_pct = hp_pct
	atk_bonus_pct = atk_pct
	max_hp = maxi(roundi(float(max_hp) * (1.0 + hp_pct)), 1)
	current_hp = clampi(roundi(float(current_hp) * (1.0 + hp_pct)), 0, max_hp)
	_update_labels_and_hp(false)
	add_energy(start_energy)


func get_effective_atk() -> int:
	var rage_bonus := 0.0
	for effect in statuses:
		if effect.type == Status.RAGE and effect.duration > 0:
			rage_bonus = maxf(rage_bonus, effect.power)
	return maxi(roundi(float(atk) * (1.0 + atk_bonus_pct + rage_bonus)), 1)


func add_energy(amount: int) -> void:
	current_energy = clampi(current_energy + amount, 0, max_energy)
	if _energy_tween:
		_energy_tween.kill()
	_energy_tween = _animate()
	_energy_tween.tween_property(energy_bar, "value", float(current_energy), 0.2)


func consume_energy() -> void:
	add_energy(-current_energy)


func add_shield(amount: int) -> void:
	if not is_alive or amount <= 0:
		return
	shield += amount
	_spawn_popup("+%d SHD" % amount, Color.CYAN, 18, -125.0)
	_update_hp_text()
	_refresh_status_row()


func heal(amount: int) -> int:
	if not is_alive or amount <= 0:
		return 0
	var restored := mini(amount, max_hp - current_hp)
	current_hp += restored
	_update_labels_and_hp()
	hp_changed.emit(current_hp, max_hp)
	_spawn_popup("+%d" % restored, StatusEffect.get_status_color(Status.HEAL), 22)
	return restored


func take_damage(amount: int, tag: String = "", gain_energy: bool = true) -> void:
	if not is_alive or amount <= 0:
		return
	var absorbed := mini(shield, amount)
	shield -= absorbed
	var remaining := amount - absorbed
	if absorbed > 0:
		_refresh_status_row()
	if remaining == 0:
		_update_hp_text()
		_spawn_popup("-%d SHD" % absorbed, Color.CYAN, 18)
	else:
		current_hp = maxi(current_hp - remaining, 0)
		is_alive = current_hp > 0
		if not is_alive:
			statuses.clear()
			shield = 0
			_refresh_status_row()
		_update_labels_and_hp()
		hp_changed.emit(current_hp, max_hp)
		_spawn_damage_popup(remaining, tag)

	if gain_energy and is_alive:
		add_energy(15)
	await play_hit()
	if not is_alive:
		await play_death()
		unit_died.emit(self)


func apply_status(effect: StatusEffect) -> void:
	if not is_alive or effect.duration <= 0:
		return
	if effect.type in [Status.NONE, Status.HEAL, Status.SHIELD]:
		return
	# Replace the source snapshot too when another caster refreshes a DoT.
	for existing in statuses:
		if existing.type == effect.type:
			statuses.erase(existing)
			break
	statuses.append(effect)
	_spawn_popup(StatusEffect.get_status_name(effect.type).to_upper(),
		StatusEffect.get_status_color(effect.type), 17, -125.0)
	_refresh_status_row()


func has_status(t: SkillData.StatusType) -> bool:
	if t == Status.SHIELD:
		return shield > 0
	for effect in statuses:
		if effect.type == t and effect.duration > 0:
			return true
	return false


func process_start_of_turn_statuses() -> Dictionary:
	var logs: Array[String] = []
	var tick := {"skip_turn": false, "skip_reason": "", "dot_logs": logs}
	for effect in statuses:
		var title := StatusEffect.get_status_name(effect.type)
		if StatusEffect.is_dot(effect.type):
			var damage := maxi(roundi(float(effect.source_atk) * effect.power), 1)
			var before := current_hp
			var blocked := mini(shield, damage)
			await take_damage(damage, StatusEffect.get_status_short(effect.type), false)
			var suffix := " (-%d SHD)" % blocked if blocked > 0 else ""
			logs.append("%s bi %s: -%d HP%s" % [unit_name, title, before - current_hp, suffix])
			if not is_alive:
				return tick
		elif StatusEffect.is_crowd_control(effect.type):
			tick.skip_turn = true
			tick.skip_reason = title
		effect.duration -= 1
	for i in range(statuses.size() - 1, -1, -1):
		if statuses[i].duration <= 0:
			statuses.remove_at(i)
	_refresh_status_row()
	return tick


func _refresh_status_row() -> void:
	for badge in status_row.get_children():
		status_row.remove_child(badge)
		badge.queue_free()
	var count := statuses.size() + int(shield > 0)
	var font_size := 11 if count <= 3 else 8
	if count >= 5:
		font_size = 7
	if shield > 0:
		_add_badge(Status.SHIELD, 0, font_size, count)
	for effect in statuses:
		_add_badge(effect.type, effect.duration, font_size, count)


func _add_badge(t: SkillData.StatusType, duration: int, font_size: int, count: int) -> void:
	var badge := Label.new()
	badge.text = StatusEffect.get_status_short(t)
	if duration > 0:
		badge.text += ("\n%d" if count >= 5 else " %d") % duration
	if count >= 5:
		badge.add_theme_constant_override("line_spacing", -4)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var padding := 2 if count <= 3 else 1
	var style_key := "%d_%d" % [int(t), padding]
	var pill: StyleBoxFlat = _badge_styles.get(style_key)
	if pill == null:
		pill = StyleBoxFlat.new()
		pill.bg_color = Color.CYAN if t == Status.SHIELD else StatusEffect.get_status_color(t)
		pill.set_corner_radius_all(6)
		pill.content_margin_left = padding
		pill.content_margin_right = padding
		_badge_styles[style_key] = pill
	badge.add_theme_stylebox_override("normal", pill)
	badge.add_theme_color_override("font_color", Color("101122"))
	badge.add_theme_font_size_override("font_size", font_size)
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_row.add_child(badge)


func play_skill_callout(skill_name: String, is_ultimate: bool = false) -> void:
	_spawn_popup(skill_name, Color.GOLD if is_ultimate else Color.CYAN,
		23 if is_ultimate else 19, -189.0)


func play_cast(is_ultimate: bool, on_cast: Callable) -> void:
	if not is_alive:
		return
	_stop_idle()
	var glow := Color(1.8, 1.45, 0.65) if is_ultimate else Color(0.7, 1.5, 1.7)
	var tween := _animate().set_trans(Tween.TRANS_SINE)
	tween.tween_property(visual_root, "modulate", glow, 0.23)
	tween.parallel().tween_property(visual_root, "scale", Vector2(1.09, 1.15), 0.23)
	tween.parallel().tween_property(visual_root, "position:y", -10.0, 0.23)
	tween.tween_callback(on_cast)
	tween.tween_property(visual_root, "modulate", Color.WHITE, 0.28)
	tween.parallel().tween_property(visual_root, "scale", Vector2.ONE, 0.28)
	tween.parallel().tween_property(visual_root, "position:y", 0.0, 0.28)
	await tween.finished
	if is_alive:
		play_idle()


func play_hit() -> void:
	var shake_dir := 10.0 if is_enemy else -10.0
	var step := 0.05

	var tween := _animate()
	tween.tween_property(visual_root, "modulate", Color(1.6, 0.45, 0.45), step)
	tween.parallel().tween_property(visual_root, "position:x", shake_dir, step)
	tween.tween_property(visual_root, "position:x", -shake_dir * 0.6, step)
	tween.tween_property(visual_root, "modulate", Color.WHITE, step * 1.5)
	tween.parallel().tween_property(visual_root, "position:x", 0.0, step * 1.5)
	await tween.finished


func play_death() -> void:
	_stop_idle()
	var death_time := 0.40
	var fall_angle := 0.45 if is_enemy else -0.45

	var tween := _animate().set_parallel(true)
	tween.tween_property(visual_root, "rotation", fall_angle, death_time)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "modulate:a", 0.0, death_time)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tween.finished
	visible = false


func _spawn_damage_popup(damage: int, tag: String = "") -> void:
	var title := "-%d %s" % [damage, tag] if tag != "" else "-%d" % damage
	var color := Color(1.0, 0.32, 0.26)
	if tag == "KHAC HE":
		color = Color.GOLD
	elif tag == "BI KHAC":
		color = Color(0.62, 0.73, 0.84)
	_spawn_popup(title, color, 18 if tag != "" else 24)


func _spawn_popup(title: String, color: Color, font_size: int, y: float = -155.0) -> void:
	var popup := Label.new()
	popup.set_meta("battle_popup", true)
	popup.text = title
	popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup.add_theme_font_size_override("font_size", font_size)
	popup.add_theme_color_override("font_color", color)
	popup.add_theme_color_override("font_outline_color", Color.BLACK)
	popup.add_theme_constant_override("outline_size", 5)
	popup.position = Vector2(-150.0, y)
	popup.size = Vector2(300.0, 32.0)
	popup.z_index = 50
	add_child(popup)

	var duration := 0.65
	var tween := _animate().set_parallel(true)
	tween.tween_property(popup, "position:y", popup.position.y - 48.0, duration)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "modulate:a", 0.0, duration)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(popup.queue_free)


func _spawn_test_hint() -> void:
	var hint := Label.new()
	hint.text = "TEST UNIT (F6): [Space] Tan cong | [H] Nhan 250 sat thuong | [K] Ha guc | [R] Hoi sinh"
	hint.position = Vector2(-360.0, -390.0)
	hint.size = Vector2(720.0, 36.0)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 18)
	add_child(hint)
