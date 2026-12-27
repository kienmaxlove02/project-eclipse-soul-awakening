extends Control

const GOLD := Color("ffda90")
const GREEN := Color("85efbd")
const MUTED := Color("97a3bd")

var selected_stage_id: int
var _stages: Array[Dictionary]
var _buttons: Array[Button] = []


func _ready() -> void:
	%BackButton.pressed.connect(GameManager.navigate_to.bind("lobby"))
	%FormationButton.pressed.connect(GameManager.navigate_to.bind("heroes"))
	%FightButton.pressed.connect(_fight)
	%Gold.text = "Gold   %d" % GameManager.gold
	%Crystals.text = "Crystals   %d" % GameManager.soul_crystals
	%ShardCount.text = "Manh Soul Core: %d / 7" % GameManager.highest_stage_cleared
	_stages = GameManager.get_campaign_stages()
	for stage in _stages:
		_add_stage(stage)
	_select_stage(mini(GameManager.highest_stage_cleared + 1, _stages.size()))


func _add_stage(stage: Dictionary) -> void:
	var cleared: bool = stage.id <= GameManager.highest_stage_cleared
	var button := Button.new()
	button.custom_minimum_size.y = 56
	button.size_flags_vertical = SIZE_EXPAND_FILL
	button.disabled = not GameManager.is_stage_unlocked(stage.id)
	button.toggle_mode = true
	button.text = "   " + stage.name
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 19)
	button.pressed.connect(_select_stage.bind(stage.id))
	%Stages.add_child(button)
	_buttons.append(button)

	var badge := Label.new()
	button.add_child(badge)
	badge.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.offset_left = -126
	badge.offset_right = -14
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.mouse_filter = MOUSE_FILTER_IGNORE
	badge.text = "KHOA" if button.disabled else ("DA VUOT" if cleared else "MO KHOA")
	badge.modulate = MUTED if button.disabled else (GREEN if cleared else GOLD)


func _select_stage(id: int) -> void:
	selected_stage_id = id
	for index in _buttons.size():
		_buttons[index].set_pressed_no_signal(index + 1 == id)
		_buttons[index].text = (" > " if index + 1 == id else "   ") + _stages[index].name
	var stage := _stages[id - 1]
	%StageName.text = stage.name
	%ShardName.text = stage.shard_name
	%ShardName.modulate = UnitData.get_element_color(stage.element).lightened(0.3)
	for child in %Enemies.get_children():
		%Enemies.remove_child(child)
		child.queue_free()
	var recommended := 0
	for enemy in GameManager.build_stage_enemy_team(id):
		# Mirror GameManager.get_hero_power for the scaled enemy roster.
		recommended += roundi(enemy.max_hp * 0.35 + enemy.atk * 3.0 + enemy.def * 2.2 + enemy.spd * 2.5)
		_add_enemy(enemy)
	var power := GameManager.get_team_power()
	%Power.text = "De nghi   %d         /         Luc chien   %d" % [recommended, power]
	%Power.add_theme_color_override("font_color", GREEN if power >= recommended else Color("ffac93"))
	%FirstClear.text = "Lan dau    %d Gold   /   %d Crystals   /   %d Tickets" % [
		stage.first_clear.gold, stage.first_clear.crystals, stage.first_clear.tickets,
	]
	%FirstClear.modulate = MUTED if id <= GameManager.highest_stage_cleared else Color.WHITE
	%Repeat.text = "Choi lai    %d Gold   /   %d Crystals" % [stage.repeat.gold, stage.repeat.crystals]


func _add_enemy(enemy: UnitData) -> void:
	var row := PanelContainer.new()
	row.size_flags_vertical = SIZE_EXPAND_FILL
	var boss := enemy.role == "Boss"
	row.add_theme_stylebox_override("panel", get_theme_stylebox("hover" if boss else "disabled", "Button"))
	%Enemies.add_child(row)
	var cells := HBoxContainer.new()
	row.add_child(cells)
	var title := Label.new()
	title.text = "   " + enemy.unit_name
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.modulate = GOLD if boss else Color.WHITE
	cells.add_child(title)
	var role := Label.new()
	role.text = "BOSS" if boss else enemy.role
	role.modulate = GOLD if boss else MUTED
	cells.add_child(role)
	var element := Label.new()
	element.text = UnitData.get_element_name(enemy.element)
	element.custom_minimum_size.x = 120
	element.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	element.modulate = UnitData.get_element_color(enemy.element).lightened(0.3)
	cells.add_child(element)


func _fight() -> void:
	if GameManager.is_stage_unlocked(selected_stage_id):
		GameManager.active_stage_id = selected_stage_id
		GameManager.navigate_to("battle", {"stage_id": selected_stage_id})
