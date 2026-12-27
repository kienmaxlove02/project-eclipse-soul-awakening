extends Control

const GOLD := Color("#ffda90")
const PALE := Color("#bacdeb")
const POSITIONS := ["HANG TRUOC 1", "HANG TRUOC 2", "HANG SAU 1", "HANG SAU 2", "HANG SAU 3"]
const HINT := "Chon anh hung, sau do cham vi tri de xep doi."

var selected_hero_id: String
var _cards: Dictionary[String, Button] = {}
var _gear_buttons: Dictionary[String, Button] = {}
var _slots: Array[Button] = []
var _timer := Timer.new()


func _ready() -> void:
	%BackButton.pressed.connect(GameManager.navigate_to.bind("lobby"))
	%LevelUpButton.pressed.connect(func() -> void: GameManager.level_up_hero(selected_hero_id))
	%StarUpButton.pressed.connect(func() -> void: GameManager.star_up_hero(selected_hero_id))
	for hero in GameManager.get_all_hero_catalog():
		_add_card(hero)
	for slot: String in GameManager.GEAR_SLOTS:
		var row := HBoxContainer.new()
		%Gear.add_child(row)
		var caption := _label(row, "", 16, PALE)
		caption.name = "Caption"
		caption.size_flags_horizontal = SIZE_EXPAND_FILL
		var button := Button.new()
		button.custom_minimum_size = Vector2(175, 46)
		button.pressed.connect(_upgrade_gear.bind(slot))
		row.add_child(button)
		_gear_buttons[slot] = button
	for index in GameManager.TEAM_SIZE:
		var button := Button.new()
		button.custom_minimum_size.y = 66
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.pressed.connect(_assign.bind(index))
		%Slots.add_child(button)
		_slots.append(button)
	add_child(_timer)
	_timer.one_shot = true
	_timer.timeout.connect(_show_hint)
	GameManager.resources_changed.connect(_refresh)
	GameManager.roster_changed.connect(_refresh)
	GameManager.formation_changed.connect(_refresh)
	_select(_cards.keys()[0])


func _exit_tree() -> void:
	for event: Signal in [GameManager.resources_changed, GameManager.roster_changed, GameManager.formation_changed]:
		if event.is_connected(_refresh):
			event.disconnect(_refresh)


func _label(parent: Control, title: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = title
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _add_card(hero: UnitData) -> void:
	var card := Button.new()
	card.name = hero.id
	card.custom_minimum_size.y = 78
	card.pressed.connect(_select.bind(hero.id))
	%HeroList.add_child(card)
	_cards[hero.id] = card
	var color := UnitData.get_element_color(hero.element)
	var badge := _label(card, "◆  " + UnitData.Rarity.keys()[hero.rarity], 16, color.lightened(0.2))
	badge.position = Vector2(12, 11)
	_label(card, hero.unit_name, 19, Color.WHITE).position = Vector2(86, 8)
	_label(card, hero.role, 15, PALE).position = Vector2(12, 43)
	var tag := _label(card, "DOI HINH", 14, GOLD)
	tag.name = "Team"
	tag.position = Vector2(245, 13)
	var progress := _label(card, "", 15, GOLD)
	progress.name = "Progress"
	progress.position = Vector2(151, 43)
	progress.size.x = 165
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _select(id: String) -> void:
	selected_hero_id = id
	_timer.stop()
	_show_hint()
	_refresh()


func _upgrade_gear(slot: String) -> void:
	GameManager.upgrade_gear(selected_hero_id, slot)


func _show_hint() -> void:
	%Feedback.text = HINT if GameManager.is_hero_owned(selected_hero_id) else "CHUA SO HUU"


func _assign(index: int) -> void:
	if GameManager.set_formation_slot(index, selected_hero_id):
		%Feedback.text = "%s  →  %s" % [GameManager.get_base_hero(selected_hero_id).unit_name, POSITIONS[index]]
	else:
		%Feedback.text = "CHUA SO HUU - Khong the xep doi"
	_timer.start(2.0)


func _refresh() -> void:
	%Resources.text = "Gold  %d      Ngoc  %d      Luc chien doi  %d" % [
		GameManager.gold, GameManager.soul_crystals, GameManager.get_team_power()
	]
	for id in _cards:
		var state := GameManager.get_hero_state(id)
		var card := _cards[id]
		card.get_node("Team").visible = id in GameManager.formation
		card.get_node("Progress").text = "CHUA SO HUU" if state.is_empty() else "Lv. %d   %s" % [
			state.level, "★".repeat(state.stars)
		]
		_highlight(card, id == selected_hero_id)
	var resonance := GameManager.get_active_resonance_summary()
	%Resonance.text = "SOUL RESONANCE    /    %s    %s" % [resonance.name, resonance.desc]
	for index in _slots.size():
		var hero := GameManager.get_base_hero(GameManager.formation[index])
		var button := _slots[index]
		button.text = "%s\n%s" % [POSITIONS[index], hero.unit_name]
		button.add_theme_color_override("font_color", UnitData.get_element_color(hero.element).lightened(0.4))
		_highlight(button, hero.id == selected_hero_id)
	_refresh_details()
	if _timer.is_stopped():
		_show_hint()


func _highlight(button: Button, selected: bool) -> void:
	if selected:
		button.add_theme_stylebox_override("normal", button.get_theme_stylebox("hover"))
	else:
		button.remove_theme_stylebox_override("normal")


func _refresh_details() -> void:
	var id := selected_hero_id
	var unit := GameManager.build_scaled_unit_data(id)
	var state := GameManager.get_hero_state(id)
	var level: int = state.get("level", 1)
	var stars: int = state.get("stars", 1)
	var shards: int = state.get("shards", 0)
	var cost := GameManager.get_star_up_shard_cost(id)
	var max_stars := stars >= GameManager.MAX_HERO_STARS
	%HeroName.text = unit.unit_name
	%HeroName.modulate = UnitData.get_element_color(unit.element).lightened(0.25)
	%Power.text = "Luc chien   %d" % GameManager.get_hero_power(id)
	%Identity.text = "%s    /    %s    /    %s" % [
		UnitData.Rarity.keys()[unit.rarity], UnitData.get_element_name(unit.element), unit.role
	]
	var target := "MAX" if max_stars else str(cost)
	%Progress.text = "CHUA SO HUU" if state.is_empty() else "Lv. %d / %d     %s     Manh  %d / %s" % [
		level, GameManager.MAX_HERO_LEVEL, "★".repeat(stars), shards, target
	]
	%Stats.text = "HP  %d     ATK  %d     DEF  %d     SPD  %d" % [unit.max_hp, unit.atk, unit.def, unit.spd]
	_set_cost(%LevelUpButton, "NANG CAP", GameManager.get_level_up_cost(id), level >= GameManager.MAX_HERO_LEVEL)
	_set_cost(%StarUpButton, "TANG SAO", cost, max_stars, shards)
	var gear: Dictionary = state.get("gear", {})
	for slot in _gear_buttons:
		var button := _gear_buttons[slot]
		var rank: int = gear.get(slot, 0)
		button.get_node("../Caption").text = "%s   Lv. %d/%d" % [slot.capitalize(), rank, GameManager.MAX_GEAR_LEVEL]
		_set_cost(button, "NANG CAP", GameManager.get_gear_upgrade_cost(id, slot), rank >= GameManager.MAX_GEAR_LEVEL)
	_show_skills(unit)


func _set_cost(button: Button, action: String, cost: int, maximum: bool, shards: int = -1) -> void:
	var currency := " Manh" if shards >= 0 else "g"
	var available := shards if shards >= 0 else GameManager.gold
	button.disabled = true
	if not GameManager.is_hero_owned(selected_hero_id):
		button.text = "CHUA SO HUU"
	elif maximum:
		button.text = action + " (MAX)"
	elif available < cost:
		button.text = "THIEU %d%s" % [cost - available, currency]
	else:
		button.disabled = false
		button.text = "%s (%d%s)" % [action, cost, currency]


func _show_skills(unit: UnitData) -> void:
	if %Skills.has_meta("hero") and %Skills.get_meta("hero") == unit.id:
		return
	%Skills.set_meta("hero", unit.id)
	for child in %Skills.get_children():
		child.queue_free()
	for skill: SkillData in [unit.basic_skill, unit.active_skill, unit.passive_skill, unit.ultimate_skill]:
		var section := VBoxContainer.new()
		section.size_flags_vertical = SIZE_EXPAND_FILL
		section.alignment = BoxContainer.ALIGNMENT_CENTER
		%Skills.add_child(section)
		var kind: String = SkillData.SkillType.keys()[skill.skill_type]
		_label(section, kind + "    /    " + skill.skill_name, 17, GOLD)
		var body := _label(section, skill.description, 16, PALE)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
