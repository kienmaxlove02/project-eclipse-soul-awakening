extends Node

signal resources_changed
signal roster_changed
signal formation_changed
signal campaign_changed
signal scene_requested(screen_name: String, payload: Dictionary)

const MAX_HERO_LEVEL := 60
const MAX_HERO_STARS := 5
const MAX_GEAR_LEVEL := 10
const GEAR_SLOTS := ["weapon", "armor", "accessory", "relic"]
const SSR_PITY_MAX := 50
const SINGLE_SUMMON_COST := 300
const MULTI_SUMMON_COST := 2700
const STARTERS := ["aegis", "ignis", "lunaria", "noctis", "seraphine", "kael"]
const TEAM_SIZE := 5
const STAGE_COUNT := 7
const SHARDS_BY_RARITY := {
	UnitData.Rarity.R: 10,
	UnitData.Rarity.SR: 15,
	UnitData.Rarity.SSR: 20,
}

var player_name: String = "Soul Keeper"
var gold: int = 2500
var soul_crystals: int = 3000
var summon_tickets: int = 5
var pity_counter: int = 0
var total_summons: int = 0
var highest_stage_cleared: int = 0
var last_idle_claim_unix: int = 0
var owned_heroes: Dictionary = {}
var formation: Array[String] = []
var active_stage_id: int = 1
var save_updated_at: int = 0
var pending_cloud_sync: bool = false

var _catalog: Dictionary[String, UnitData] = {}


func _ready() -> void:
	for hero in BattleRoster.get_all_heroes():
		_catalog[hero.id] = hero
	load_game()


# Persistence
func reset_new_game() -> void:
	_restore({})


func export_save_dict() -> Dictionary:
	return {
		"player_name": player_name,
		"gold": gold,
		"soul_crystals": soul_crystals,
		"summon_tickets": summon_tickets,
		"pity_counter": pity_counter,
		"total_summons": total_summons,
		"highest_stage_cleared": highest_stage_cleared,
		"last_idle_claim_unix": last_idle_claim_unix,
		"owned_heroes": owned_heroes,
		"formation": formation,
		"active_stage_id": active_stage_id,
		"updated_at": save_updated_at,
		"pending_cloud_sync": pending_cloud_sync,
	}


func save_game(mark_dirty: bool = true) -> Error:
	if mark_dirty:
		save_updated_at = int(Time.get_unix_time_from_system())
		pending_cloud_sync = true
	var err := SaveManager.save_data(export_save_dict())
	if err == OK and mark_dirty and is_instance_valid(CloudSync):
		CloudSync.mark_dirty()
	return err


func mark_cloud_synced(synced_ts: int) -> void:
	if synced_ts >= save_updated_at:
		pending_cloud_sync = false
		save_game(false)


func apply_remote_save(remote_data: Dictionary, remote_ts: int) -> bool:
	if remote_data.is_empty():
		return false
	var remote_stage := _read_int(remote_data, "highest_stage_cleared")
	if remote_ts <= save_updated_at and remote_stage <= highest_stage_cleared:
		return false
	_restore(remote_data)
	save_updated_at = maxi(remote_ts, int(Time.get_unix_time_from_system()))
	pending_cloud_sync = false
	save_game(false)
	resources_changed.emit()
	roster_changed.emit()
	formation_changed.emit()
	campaign_changed.emit()
	return true


func load_game() -> void:
	_restore(SaveManager.load_data())


# JSON numbers arrive as floats. Reject other types before converting.
func _read_int(data: Dictionary, key: String, fallback: int = 0) -> int:
	var value: Variant = data.get(key)
	if value is int or (value is float and is_finite(value)):
		return maxi(0, int(value))
	return fallback


func _hero_state(raw: Variant = {}) -> Dictionary:
	var data: Dictionary = raw if raw is Dictionary else {}
	var saved_gear: Dictionary = data.gear if data.get("gear") is Dictionary else {}
	var gear: Dictionary = {}
	for slot: String in GEAR_SLOTS:
		gear[slot] = mini(_read_int(saved_gear, slot), MAX_GEAR_LEVEL)
	return {
		"level": clampi(_read_int(data, "level"), 1, MAX_HERO_LEVEL),
		"stars": clampi(_read_int(data, "stars"), 1, MAX_HERO_STARS),
		"shards": _read_int(data, "shards"),
		"gear": gear,
	}


func _restore(data: Dictionary) -> void:
	player_name = data.player_name if data.get("player_name") is String else "Soul Keeper"
	gold = _read_int(data, "gold", 2500)
	soul_crystals = _read_int(data, "soul_crystals", 3000)
	summon_tickets = _read_int(data, "summon_tickets", 5)
	pity_counter = mini(_read_int(data, "pity_counter"), SSR_PITY_MAX - 1)
	total_summons = _read_int(data, "total_summons")
	highest_stage_cleared = mini(_read_int(data, "highest_stage_cleared"), STAGE_COUNT)
	active_stage_id = clampi(_read_int(data, "active_stage_id"), 1, STAGE_COUNT)
	last_idle_claim_unix = _read_int(data, "last_idle_claim_unix", int(Time.get_unix_time_from_system()) - 180)
	save_updated_at = _read_int(data, "updated_at", 0)
	pending_cloud_sync = bool(data.get("pending_cloud_sync", false))

	var saved: Dictionary = data.owned_heroes if data.get("owned_heroes") is Dictionary else {}
	owned_heroes = {}
	for hero_id in _catalog:
		if hero_id in STARTERS or saved.has(hero_id):
			owned_heroes[hero_id] = _hero_state(saved.get(hero_id))
	_restore_formation(data.get("formation"))


func _restore_formation(saved: Variant) -> void:
	formation = []
	formation.resize(TEAM_SIZE)
	if saved is Array:
		for index in mini(saved.size(), TEAM_SIZE):
			var hero_id: Variant = saved[index]
			if hero_id is String and is_hero_owned(hero_id) and hero_id not in formation:
				formation[index] = hero_id
	# Fill only the holes so valid front and back positions survive repair.
	for starter: String in STARTERS:
		var empty := formation.find("")
		if empty == -1:
			break
		if starter not in formation:
			formation[empty] = starter


# Heroes and formation
func get_all_hero_catalog() -> Array[UnitData]:
	return _catalog.values()


func get_base_hero(hero_id: String) -> UnitData:
	return _catalog.get(hero_id)


func is_hero_owned(hero_id: String) -> bool:
	return owned_heroes.has(hero_id) and _catalog.has(hero_id)


func get_hero_state(hero_id: String) -> Dictionary:
	return owned_heroes.get(hero_id, {})


func build_scaled_unit_data(hero_id: String) -> UnitData:
	var base := get_base_hero(hero_id)
	if base == null:
		return null
	var state := get_hero_state(hero_id)
	if state.is_empty():
		state = _hero_state()
	var level: int = state.level
	var stars: int = state.stars
	var gear: Dictionary = state.gear
	var weapon: int = gear.weapon
	var armor: int = gear.armor
	var accessory: int = gear.accessory
	var relic: int = gear.relic
	var lv_mult := 1.0 + float(level - 1) * 0.07
	var star_mult := 1.0 + float(stars - 1) * 0.12
	var spd_lv := int((level - 1) / 5.0)
	var scaled := base.duplicate() as UnitData
	scaled.max_hp = roundi(base.max_hp * lv_mult * star_mult) + armor * 90 + relic * 70
	scaled.atk = roundi(base.atk * lv_mult * star_mult) + weapon * 18 + (accessory + relic) * 10
	scaled.def = roundi(base.def * lv_mult * star_mult) + armor * 12 + relic * 8
	scaled.spd = base.spd + spd_lv + accessory * 4
	SkillLibrary.assign_skills(scaled)
	return scaled


func get_player_battle_team() -> Array[UnitData]:
	var team: Array[UnitData] = []
	for hero_id in formation:
		team.append(build_scaled_unit_data(hero_id))
	return team


func get_hero_power(hero_id: String) -> int:
	var u := build_scaled_unit_data(hero_id)
	if u == null:
		return 0
	return roundi(u.max_hp * 0.35 + u.atk * 3.0 + u.def * 2.2 + u.spd * 2.5)


func get_team_power() -> int:
	var power := 0
	for hero_id in formation:
		power += get_hero_power(hero_id)
	return power


func get_level_up_cost(hero_id: String) -> int:
	var state := get_hero_state(hero_id)
	return 120 + (int(state.level) - 1) * 85 if not state.is_empty() else 0


func level_up_hero(hero_id: String) -> bool:
	var cost := get_level_up_cost(hero_id)
	if not is_hero_owned(hero_id) or owned_heroes[hero_id].level >= MAX_HERO_LEVEL or gold < cost:
		return false
	gold -= cost
	owned_heroes[hero_id].level += 1
	resources_changed.emit()
	roster_changed.emit()
	save_game()
	return true


func get_gear_upgrade_cost(hero_id: String, slot: String) -> int:
	if not is_hero_owned(hero_id) or slot not in GEAR_SLOTS:
		return 0
	return 150 + int(owned_heroes[hero_id].gear[slot]) * 110


func upgrade_gear(hero_id: String, slot: String) -> bool:
	var cost := get_gear_upgrade_cost(hero_id, slot)
	if cost == 0 or gold < cost or owned_heroes[hero_id].gear[slot] >= MAX_GEAR_LEVEL:
		return false
	gold -= cost
	owned_heroes[hero_id].gear[slot] += 1
	resources_changed.emit()
	roster_changed.emit()
	save_game()
	return true


func get_star_up_shard_cost(hero_id: String) -> int:
	return 20 * int(get_hero_state(hero_id).get("stars", 0))


func star_up_hero(hero_id: String) -> bool:
	var state := get_hero_state(hero_id)
	var cost := get_star_up_shard_cost(hero_id)
	if not is_hero_owned(hero_id) or state.stars >= MAX_HERO_STARS or state.shards < cost:
		return false
	state.shards -= cost
	state.stars += 1
	roster_changed.emit()
	save_game()
	return true


func set_formation_slot(slot_index: int, hero_id: String) -> bool:
	if slot_index < 0 or slot_index >= TEAM_SIZE or not is_hero_owned(hero_id):
		return false
	var previous := formation.find(hero_id)
	if previous != -1:
		formation[previous] = formation[slot_index]
	formation[slot_index] = hero_id
	formation_changed.emit()
	save_game()
	return true


func get_active_resonance_summary() -> Dictionary:
	var elements: Dictionary[UnitData.Element, bool] = {}
	for hero_id in formation:
		var element := get_base_hero(hero_id).element
		if elements.has(element):
			return {
				"name": "%s Resonance" % UnitData.get_element_name(element),
				"desc": "+10% HP, +10% ATK, +15 Energy",
				"hp_pct": 0.10, "atk_pct": 0.10, "start_energy": 15,
			}
		elements[element] = true
	if elements.size() >= 4:
		return {
			"name": "Prismatic Harmony", "desc": "+10% ATK, +15 Energy",
			"hp_pct": 0.0, "atk_pct": 0.10, "start_energy": 15,
		}
	return {"name": "None", "desc": "", "hp_pct": 0.0, "atk_pct": 0.0, "start_energy": 0}


# Summoning
func get_summon_cost(count: int) -> Dictionary:
	if count != 1 and count != 10:
		return {"tickets": 0, "crystals": 0, "can_afford": false}
	var tickets := mini(count, summon_tickets)
	var price := SINGLE_SUMMON_COST if count == 1 else int(MULTI_SUMMON_COST / 10.0)
	var crystals := (count - tickets) * price
	return {"tickets": tickets, "crystals": crystals, "can_afford": soul_crystals >= crystals}


func can_afford_summon(count: int) -> bool:
	return get_summon_cost(count).can_afford


func _roll_rarity(hard_pity: bool, guarantee_sr: bool) -> UnitData.Rarity:
	var roll := randf()
	if hard_pity or roll < 0.04:
		return UnitData.Rarity.SSR
	if guarantee_sr or roll < 0.30:
		return UnitData.Rarity.SR
	return UnitData.Rarity.R


func summon_heroes(count: int) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var cost := get_summon_cost(count)
	if not cost.can_afford:
		return results
	summon_tickets -= cost.tickets
	soul_crystals -= cost.crystals
	var pools: Dictionary = {
		UnitData.Rarity.R: [], UnitData.Rarity.SR: [], UnitData.Rarity.SSR: [],
	}
	for hero in get_all_hero_catalog():
		pools[hero.rarity].append(hero)

	var has_sr_or_better := false
	for index in count:
		total_summons += 1
		pity_counter += 1
		var hard_pity := pity_counter >= SSR_PITY_MAX
		var rarity := _roll_rarity(hard_pity, index == 9 and not has_sr_or_better)
		if rarity == UnitData.Rarity.SSR:
			pity_counter = 0
		if rarity != UnitData.Rarity.R:
			has_sr_or_better = true
		var hero: UnitData = pools[rarity].pick_random()
		var is_new := not is_hero_owned(hero.id)
		var shards := 0
		if is_new:
			owned_heroes[hero.id] = _hero_state()
		else:
			shards = SHARDS_BY_RARITY[rarity]
			owned_heroes[hero.id].shards += shards
		results.append({
			"hero": hero, "is_new": is_new,
			"shards_gained": shards, "pity_triggered": hard_pity,
		})
	resources_changed.emit()
	roster_changed.emit()
	save_game()
	return results


# Campaign
func _stage(
	id: int, title: String, shard: String, scale: float, element: UnitData.Element,
	boss: String, boss_slot: int, first_gold: int, first_crystals: int,
	tickets: int, repeat_gold: int, repeat_crystals: int
) -> Dictionary:
	return {
		"id": id, "name": title, "shard_name": shard, "scale": scale,
		"element": element, "boss_name": boss, "boss_slot": boss_slot,
		"first_clear": {"gold": first_gold, "crystals": first_crystals, "tickets": tickets},
		"repeat": {"gold": repeat_gold, "crystals": repeat_crystals, "tickets": 0},
	}


func get_campaign_stages() -> Array[Dictionary]:
	return [
		_stage(1, "1-1 Ashen Outskirts", "Shard of Embers", 0.90, UnitData.Element.FIRE,
			"Cinder Warden", 0, 600, 400, 2, 220, 40),
		_stage(2, "2-1 Frostveil Pass", "Shard of Frost", 1.08, UnitData.Element.ICE,
			"Frostveil Huntress", 3, 800, 450, 2, 300, 50),
		_stage(3, "3-1 Shadowfen Marsh", "Shard of Venom", 1.28, UnitData.Element.NATURE,
			"Venom Matriarch", 3, 1050, 500, 2, 380, 60),
		_stage(4, "4-1 Thunderpeak Spire", "Shard of Storms", 1.52, UnitData.Element.LIGHTNING,
			"Stormbreaker", 0, 1350, 550, 3, 480, 75),
		_stage(5, "5-1 Sunlit Citadel", "Shard of Dawn", 1.80, UnitData.Element.LIGHT,
			"Dawn Sentinel", 0, 1700, 650, 3, 600, 90),
		_stage(6, "6-1 Obsidian Rift", "Shard of Dusk", 2.15, UnitData.Element.DARK,
			"Rift Oracle", 3, 2100, 800, 4, 750, 110),
		_stage(7, "7-1 Throne of the Eclipse", "Crown Soul Core", 2.55, UnitData.Element.DARK,
			"Eclipse Sovereign", 0, 3000, 1200, 5, 1000, 150),
	]


func is_stage_unlocked(stage_id: int) -> bool:
	return stage_id >= 1 and stage_id <= mini(highest_stage_cleared + 1, STAGE_COUNT)


func build_stage_enemy_team(stage_id: int) -> Array[UnitData]:
	if stage_id < 1 or stage_id > STAGE_COUNT:
		return []
	var stage := get_campaign_stages()[stage_id - 1]
	var team := BattleRoster.get_default_enemy_team()
	# Put the golem and archer in the boss positions for their own chapters.
	if stage_id == 1:
		var knight := team[0]
		team[0] = team[1]
		team[1] = knight
	elif stage_id == 2:
		var mage := team[3]
		team[3] = team[4]
		team[4] = mage
	var scale: float = stage.scale
	for index in team.size():
		var enemy := team[index]
		if index == stage.boss_slot:
			enemy.unit_name = stage.boss_name
			enemy.role = "Boss"
			enemy.rarity = UnitData.Rarity.SSR
		if index == stage.boss_slot or index == 1 or index == 2:
			enemy.element = stage.element
		enemy.max_hp = roundi(enemy.max_hp * scale)
		enemy.atk = roundi(enemy.atk * scale)
		enemy.def = roundi(enemy.def * scale)
		enemy.spd = roundi(enemy.spd * scale)
		SkillLibrary.assign_skills(enemy)
	return team


func complete_campaign_stage(stage_id: int) -> Dictionary:
	if not is_stage_unlocked(stage_id):
		return {}
	var stage := get_campaign_stages()[stage_id - 1]
	var first_clear := stage_id > highest_stage_cleared
	var reward: Dictionary = stage["first_clear" if first_clear else "repeat"]
	gold += reward.gold
	soul_crystals += reward.crystals
	summon_tickets += reward.tickets
	highest_stage_cleared = maxi(highest_stage_cleared, stage_id)
	resources_changed.emit()
	campaign_changed.emit()
	save_game()
	return {
		"first_clear": first_clear, "gold": reward.gold, "crystals": reward.crystals,
		"tickets": reward.tickets, "shard_name": stage.shard_name,
	}


# Idle rewards and navigation
func get_pending_idle_rewards() -> Dictionary:
	var elapsed := clampi(int(Time.get_unix_time_from_system()) - last_idle_claim_unix, 0, 43200)
	var rate_mult := 1.0 + float(highest_stage_cleared) * 0.35
	var earned_gold := floori(elapsed * 0.6 * rate_mult)
	var crystals := floori(elapsed * 0.08 * rate_mult)
	return {
		"seconds": elapsed, "gold": earned_gold, "crystals": crystals,
		"can_claim": earned_gold > 0 or crystals > 0,
	}


func claim_idle_rewards() -> Dictionary:
	var reward := get_pending_idle_rewards()
	if reward.can_claim:
		gold += reward.gold
		soul_crystals += reward.crystals
		last_idle_claim_unix = int(Time.get_unix_time_from_system())
		resources_changed.emit()
		save_game()
	return reward


func navigate_to(screen_name: String, payload: Dictionary = {}) -> void:
	scene_requested.emit(screen_name, payload)
