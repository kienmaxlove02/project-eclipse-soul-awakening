extends Control

const RARITY_COLORS := [Color("#74baff"), Color("#ca95ff"), Color("#ffce79")]
const PROMPT := "Bam Trieu Hoi de chieu mo anh hung!"

var _message := PROMPT
var _revealing := false


func _ready() -> void:
	resized.connect(queue_redraw)
	%BackButton.pressed.connect(GameManager.navigate_to.bind("lobby"))
	%Summon1Button.pressed.connect(_summon.bind(1))
	%Summon10Button.pressed.connect(_summon.bind(10))
	GameManager.resources_changed.connect(_refresh)
	%ResultsGrid.columns = 3
	for hero in GameManager.get_all_hero_catalog():
		if hero.rarity == UnitData.Rarity.SSR:
			_add_card(hero)
	_refresh()
	_load_remote_banner()


func _load_remote_banner() -> void:
	if not is_instance_valid(RemoteArt):
		return
	var remote_rect := TextureRect.new()
	remote_rect.name = "RemoteBanner"
	remote_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	remote_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	remote_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	remote_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	remote_rect.modulate = Color(1.0, 1.0, 1.0, 0.28)
	remote_rect.visible = false
	add_child(remote_rect)
	move_child(remote_rect, 0)
	RemoteArt.apply_to_texture_rect("summon_banner", remote_rect, 1280)


func _exit_tree() -> void:
	if GameManager.resources_changed.is_connected(_refresh):
		GameManager.resources_changed.disconnect(_refresh)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0a0e23"))
	var center := Vector2(size.x * 0.5, 95)
	for radius in range(650, 0, -10):
		draw_circle(center, radius, Color(0.38, 0.28, 0.65, 0.022))
	var rng := RandomNumberGenerator.new()
	rng.seed = 521
	for i in 190:
		var point := Vector2(rng.randf() * size.x, rng.randf() * size.y)
		draw_circle(point, rng.randf_range(0.5, 1.7), Color(1, 0.91, 0.7, rng.randf_range(0.2, 0.8)))
	for radius in range(150, 59, -3):
		draw_circle(center, radius, Color(1, 0.48, 0.28, 0.045))
	draw_circle(center, 61, Color("#12152f"))
	draw_arc(center, 61, 0, TAU, 128, Color("#ffdc91"), 3, true)
	for side in [-1, 1]:
		draw_line(center + Vector2(side * 250, -10), center + Vector2(side * 470, -10), Color("#b69163"))


func _refresh() -> void:
	%Resources.text = "Ve  %d      Ngoc  %d      Gold  %d" % [
		GameManager.summon_tickets, GameManager.soul_crystals, GameManager.gold
	]
	%PityBar.max_value = GameManager.SSR_PITY_MAX
	%PityBar.value = GameManager.pity_counter
	%PityLabel.text = "Bao hiem SSR: %d / %d" % [GameManager.pity_counter, GameManager.SSR_PITY_MAX]
	%Total.text = "Tong trieu hoi: %d" % GameManager.total_summons
	var single := _update_price(%Summon1Button, 1)
	var multi := _update_price(%Summon10Button, 10)
	var warning := ""
	if not single:
		warning = "Khong du Ve va Ngoc de trieu hoi."
	elif not multi:
		warning = "Khong du Ve va Ngoc cho x10."
	%Status.text = _message if warning.is_empty() else _message + "     /     " + warning
	%Status.modulate = Color.WHITE if warning.is_empty() else Color("#ffcd94")


func _update_price(button: Button, count: int) -> bool:
	var cost := GameManager.get_summon_cost(count)
	var parts := PackedStringArray()
	if cost.tickets > 0:
		parts.append("%d Ve" % cost.tickets)
	if cost.crystals > 0:
		parts.append("%d Ngoc" % cost.crystals)
	button.text = "TRIEU HOI x%d (%s)" % [count, " + ".join(parts)]
	button.disabled = _revealing or not cost.can_afford
	return cost.can_afford


func _summon(count: int) -> void:
	if _revealing:
		return
	_revealing = true
	var results := GameManager.summon_heroes(count)
	if results.is_empty():
		_finish_reveal()
		return
	AudioManager.play_summon(results.any(func(pull: Dictionary) -> bool:
		return pull.hero.rarity == UnitData.Rarity.SSR
	))
	for child in %ResultsGrid.get_children():
		%ResultsGrid.remove_child(child)
		child.queue_free()
	%ResultsGrid.columns = 5
	_message = "KET QUA TRIEU HOI   x%d" % count
	_refresh()
	var reveal := create_tween().set_parallel()
	for index in results.size():
		var result := results[index]
		var card := _add_card(result.hero, result)
		card.modulate.a = 0.0
		card.pivot_offset = card.custom_minimum_size / 2.0
		# Containers reset scale during layout, so set the starting scale on the tween.
		var pop := reveal.tween_property(card, "scale", Vector2.ONE, 0.26)
		pop.from(Vector2.ONE * 0.74).set_delay(index * 0.075)
		pop.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		reveal.tween_property(card, "modulate:a", 1.0, 0.16).set_delay(index * 0.075)
	reveal.finished.connect(_finish_reveal)


func _finish_reveal() -> void:
	_revealing = false
	_refresh()


func _add_card(hero: UnitData, result: Dictionary = {}) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(224, 192)
	%ResultsGrid.add_child(card)
	var rarity: Color = RARITY_COLORS[hero.rarity]
	var element := UnitData.get_element_color(hero.element)
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#101932").lerp(element, 0.08)
	frame.border_color = rarity
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(7)
	frame.shadow_color = Color(rarity, 0.24)
	frame.shadow_size = 6
	card.add_theme_stylebox_override("panel", frame)
	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 3)
	card.add_child(content)
	var rank: String = UnitData.Rarity.keys()[hero.rarity]
	if result.get("pity_triggered", false):
		rank = "PITY SSR!"
	_caption(content, rank, 17, rarity)
	var gem := Control.new()
	gem.custom_minimum_size.y = 46
	gem.draw.connect(_draw_gem.bind(gem, element))
	content.add_child(gem)
	_caption(content, hero.unit_name, 22, Color.WHITE)
	_caption(content, UnitData.get_element_name(hero.element) + "  /  " + hero.role, 15, element.lightened(0.38))
	if not result.is_empty():
		var reward := "MOI!" if result.is_new else "+%d Manh" % result.shards_gained
		_caption(content, reward, 17, Color("#8bf4ce") if result.is_new else rarity)
	return card


func _caption(parent: Control, title: String, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.text = title
	parent.add_child(label)


func _draw_gem(gem: Control, color: Color) -> void:
	var center := gem.size / 2.0
	gem.draw_arc(center, 19, 0, TAU, 48, Color(color, 0.65), 1.5, true)
	for side in [-1, 1]:
		var edge := center + Vector2(14 * side, 0)
		gem.draw_line(edge, center + Vector2(64 * side, 0), Color(color, 0.6))
		for direction in [-1, 1]:
			var point := center + Vector2(0, 23 * direction)
			var facet := color.lightened(0.45) if direction < 0 else color.darkened(0.25)
			gem.draw_colored_polygon(PackedVector2Array([point, edge, center]), facet if side < 0 else facet.darkened(0.28))
