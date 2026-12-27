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

var _idle_tween: Tween
var _hp_fill_style: StyleBoxFlat
var _standalone_test_mode: bool = false

@onready var shadow: Polygon2D = $Shadow
@onready var visual_root: Node2D = $VisualRoot
@onready var placeholder_body: Polygon2D = $VisualRoot/PlaceholderBody
@onready var sprite: Sprite2D = $VisualRoot/Sprite2D
@onready var name_label: Label = $NameLabel
@onready var hp_bar: ProgressBar = $HPBar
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
	hp_label.text = "%d / %d" % [current_hp, max_hp]

	var ratio := float(current_hp) / float(maxi(max_hp, 1))
	if ratio > 0.5:
		_hp_fill_style.bg_color = Color(0.24, 0.82, 0.42)
	elif ratio > 0.25:
		_hp_fill_style.bg_color = Color(0.95, 0.72, 0.18)
	else:
		_hp_fill_style.bg_color = Color(0.92, 0.24, 0.24)

	if animate:
		var tween := create_tween()
		tween.tween_property(hp_bar, "value", float(current_hp), 0.2 / battle_speed)
	else:
		hp_bar.value = float(current_hp)


func set_battle_speed(speed: float) -> void:
	battle_speed = maxf(speed, 0.5)
	if is_alive and is_node_ready():
		play_idle()


func play_idle() -> void:
	_stop_idle()
	if not is_alive:
		return

	_idle_tween = create_tween().set_loops()
	var half_cycle := 0.9 / battle_speed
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

	var dash_time := 0.22 / battle_speed
	var strike_time := 0.10 / battle_speed
	var return_time := 0.22 / battle_speed
	var lean_angle := -0.14 if is_enemy else 0.14

	var tween := create_tween()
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


func take_damage(amount: int, tag: String = "") -> void:
	if not is_alive:
		return

	var final_damage := maxi(amount, 1)
	current_hp = maxi(current_hp - final_damage, 0)
	_update_labels_and_hp(true)
	hp_changed.emit(current_hp, max_hp)
	_spawn_damage_popup(final_damage, tag)

	if current_hp <= 0:
		is_alive = false
		await play_hit()
		await play_death()
		unit_died.emit(self)
	else:
		await play_hit()


func play_hit() -> void:
	var shake_dir := 10.0 if is_enemy else -10.0
	var step := 0.05 / battle_speed

	var tween := create_tween()
	tween.tween_property(visual_root, "modulate", Color(1.6, 0.45, 0.45), step)
	tween.parallel().tween_property(visual_root, "position:x", shake_dir, step)
	tween.tween_property(visual_root, "position:x", -shake_dir * 0.6, step)
	tween.tween_property(visual_root, "modulate", Color.WHITE, step * 1.5)
	tween.parallel().tween_property(visual_root, "position:x", 0.0, step * 1.5)
	await tween.finished


func play_death() -> void:
	_stop_idle()
	var death_time := 0.40 / battle_speed
	var fall_angle := 0.45 if is_enemy else -0.45

	var tween := create_tween().set_parallel(true)
	tween.tween_property(visual_root, "rotation", fall_angle, death_time)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "modulate:a", 0.0, death_time)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tween.finished
	visible = false


func _spawn_damage_popup(damage: int, tag: String = "") -> void:
	var popup := Label.new()
	popup.text = "-%d %s" % [damage, tag] if tag != "" else "-%d" % damage
	popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup.add_theme_font_size_override("font_size", 18 if tag != "" else 24)
	var color := Color(1.0, 0.32, 0.26)
	if tag == "KHAC HE":
		color = Color.GOLD
	elif tag == "BI KHAC":
		color = Color(0.62, 0.73, 0.84)
	popup.add_theme_color_override("font_color", color)
	popup.add_theme_color_override("font_outline_color", Color.BLACK)
	popup.add_theme_constant_override("outline_size", 5)
	popup.position = Vector2(-75.0, -155.0)
	popup.size = Vector2(150.0, 32.0)
	popup.z_index = 50
	add_child(popup)

	var duration := 0.65 / battle_speed
	var tween := create_tween().set_parallel(true)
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
