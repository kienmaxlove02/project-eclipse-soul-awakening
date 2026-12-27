extends Control

const GOLD := Color("ffda90")
const PALE := Color("bacdeb")


func _ready() -> void:
	%CampaignButton.pressed.connect(GameManager.navigate_to.bind("campaign"))
	%HeroesButton.pressed.connect(GameManager.navigate_to.bind("heroes"))
	%SummonButton.pressed.connect(GameManager.navigate_to.bind("summon"))
	%QuickButton.pressed.connect(_quick_battle)
	%ClaimButton.pressed.connect(_claim)
	%CloudButton.pressed.connect(%CloudModal.open_modal)
	%IdleTimer.timeout.connect(_refresh_idle)
	GameManager.resources_changed.connect(_refresh_resources)
	if is_instance_valid(CloudSync):
		CloudSync.auth_changed.connect(_on_cloud_auth_changed)
		CloudSync.sync_status_changed.connect(_on_cloud_sync_status)
	%Landscape.draw.connect(_draw_landscape)
	%Shards.draw.connect(_draw_shards)
	%Chest.draw.connect(_draw_chest)
	%ShardCount.text = "Manh Soul Core: %d / 7" % GameManager.highest_stage_cleared
	%Power.text = "Luc chien: %d" % GameManager.get_team_power()
	for id in GameManager.formation:
		_add_hero(GameManager.get_base_hero(id), GameManager.get_hero_state(id))
	var resonance := GameManager.get_active_resonance_summary()
	%Resonance.text = "Soul Resonance    /    %s    %s" % [resonance.name, resonance.desc]
	_refresh_resources()
	_refresh_idle()
	_refresh_cloud_badge()


func _refresh_cloud_badge() -> void:
	if not is_instance_valid(CloudSync) or not CloudSync.is_logged_in():
		%CloudButton.text = "CLOUD / BXH"
	elif not CloudSync.is_online or CloudSync.has_pending_sync():
		%CloudButton.text = "OFFLINE ↻"
	else:
		%CloudButton.text = "CLOUD ✓"


func _on_cloud_auth_changed(_ok: bool, _name: String) -> void:
	_refresh_cloud_badge()


func _on_cloud_sync_status(_msg: String, _ok: bool) -> void:
	_refresh_cloud_badge()


func _exit_tree() -> void:
	if is_instance_valid(GameManager) and GameManager.resources_changed.is_connected(_refresh_resources):
		GameManager.resources_changed.disconnect(_refresh_resources)
	if is_instance_valid(CloudSync):
		if CloudSync.auth_changed.is_connected(_on_cloud_auth_changed):
			CloudSync.auth_changed.disconnect(_on_cloud_auth_changed)
		if CloudSync.sync_status_changed.is_connected(_on_cloud_sync_status):
			CloudSync.sync_status_changed.disconnect(_on_cloud_sync_status)


func _quick_battle() -> void:
	var stage := clampi(GameManager.highest_stage_cleared + 1, 1, 7)
	GameManager.navigate_to("battle", {"stage_id": stage})


func _refresh_resources() -> void:
	%Gold.text = "Gold   %d" % GameManager.gold
	%Crystals.text = "Soul Crystals   %d" % GameManager.soul_crystals
	%Tickets.text = "Summon Tickets   %d" % GameManager.summon_tickets


func _refresh_idle() -> void:
	var reward := GameManager.get_pending_idle_rewards()
	var seconds: int = reward.seconds
	%Elapsed.text = "%02d:%02d:%02d   /   12:00:00" % [floori(seconds / 3600.0), floori(seconds / 60.0) % 60, seconds % 60]
	%Pending.text = "%d Gold     %d Crystals" % [reward.gold, reward.crystals]
	%ClaimButton.disabled = not reward.can_claim
	if seconds >= 5:
		%Feedback.text = ""


func _claim() -> void:
	var reward := GameManager.claim_idle_rewards()
	if reward.can_claim:
		%Feedback.text = "Da nhan   +%d Gold   +%d Crystals" % [reward.gold, reward.crystals]
	_refresh_idle()


func _add_hero(hero: UnitData, state: Dictionary) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", get_theme_stylebox("normal", "Button"))
	%Formation.add_child(card)
	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(stack)
	var tint := UnitData.get_element_color(hero.element).lightened(0.3)
	_card_line(stack, UnitData.get_element_name(hero.element).to_upper(), 14, tint)
	_card_line(stack, hero.unit_name, 19, Color.WHITE)
	_card_line(stack, "Lv. %d" % state.level, 16, PALE)
	_card_line(stack, "★".repeat(state.stars), 17, GOLD)


func _card_line(stack: VBoxContainer, caption: String, font_size: int, tint: Color) -> void:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text = caption
	label.modulate = tint
	label.add_theme_font_size_override("font_size", font_size)
	stack.add_child(label)


func _draw_landscape() -> void:
	var sky: Control = %Landscape
	var rng := RandomNumberGenerator.new()
	rng.seed = 733
	for i in 160:
		var point := Vector2(rng.randf() * sky.size.x, rng.randf_range(70, 300))
		if point.distance_to(Vector2(sky.size.x * 0.5, 134)) > 60:
			sky.draw_circle(point, rng.randf_range(0.5, 1.5), Color(1, 0.91, 0.8, rng.randf_range(0.25, 0.9)))
	for layer in 2:
		var ridge := PackedVector2Array([Vector2(0, 360)])
		for i in 33:
			var x := i / 32.0
			var y := 260 + 52 * layer - absf(x - 0.5) * 220 + rng.randf_range(-35, 30)
			ridge.append(Vector2(x * sky.size.x, y))
		ridge.append(Vector2(sky.size.x, 360))
		sky.draw_colored_polygon(ridge, Color("27274e") if layer == 0 else Color("101632"))


func _draw_shards() -> void:
	var slots: Control = %Shards
	var stages := GameManager.get_campaign_stages()
	for i in stages.size():
		var center := slots.size * 0.5 + Vector2((i - 3) * 54, 0)
		var recovered := i < GameManager.highest_stage_cleared
		var tint := UnitData.get_element_color(stages[i].element) if recovered else Color("222b4a")
		if recovered:
			for radius in [25, 20, 15]:
				slots.draw_circle(center, radius, Color(tint, 0.16))
		var top := center + Vector2.UP * 17
		var bottom := center + Vector2.DOWN * 17
		var left := center + Vector2.LEFT * 11
		var right := center + Vector2.RIGHT * 11
		slots.draw_colored_polygon([top, left, bottom], tint)
		slots.draw_colored_polygon([top, right, bottom], tint.lightened(0.35 if recovered else 0.08))
		slots.draw_polyline([top, right, bottom, left, top], GOLD if recovered else Color("7984a4"), 1.5, true)


func _draw_chest() -> void:
	var chest: Control = %Chest
	chest.draw_set_transform(chest.size * 0.5)
	chest.draw_rect(Rect2(-34, -19, 68, 40), Color("93462f"))
	chest.draw_rect(Rect2(-34, -19, 68, 40), GOLD, false, 3)
	chest.draw_rect(Rect2(-34, -5, 68, 4), GOLD)
	for x in [-25, 21]:
		chest.draw_rect(Rect2(x, -18, 4, 38), GOLD)
	chest.draw_rect(Rect2(-8, -9, 16, 16), GOLD)
	chest.draw_circle(Vector2(0, -2), 4, Color("352444"))
