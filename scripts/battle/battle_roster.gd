class_name BattleRoster
extends RefCounted

const SkillLibrary = preload("res://scripts/battle/skill_library.gd")
static var _texture_cache: Dictionary = {}


static func _load_cached_texture(path: String) -> Texture2D:
	if _texture_cache.has(path):
		return _texture_cache[path]
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_texture_cache[path] = tex
	return tex


static func _make_unit(
	id: String, unit_name: String, element: UnitData.Element, role: String,
	rarity: UnitData.Rarity, max_hp: int, atk: int, def: int, spd: int, folder: String
) -> UnitData:
	var unit := UnitData.new()
	unit.id = id
	unit.unit_name = unit_name
	unit.element = element
	unit.role = role
	unit.rarity = rarity
	unit.max_hp = max_hp
	unit.atk = atk
	unit.def = def
	unit.spd = spd

	var path := "res://assets/characters/%s/%s.png" % [folder, id]
	unit.sprite_texture = _load_cached_texture(path)
	SkillLibrary.assign_skills(unit)
	return unit


static func get_all_heroes() -> Array[UnitData]:
	return [
		_make_unit("ignis", "Ignis", UnitData.Element.FIRE, "Fighter", UnitData.Rarity.SSR, 1300, 300, 125, 110, "heroes"),
		_make_unit("lunaria", "Lunaria", UnitData.Element.ICE, "Mage / Control", UnitData.Rarity.SSR, 980, 305, 90, 105, "heroes"),
		_make_unit("noctis", "Noctis", UnitData.Element.DARK, "Assassin", UnitData.Rarity.SSR, 900, 320, 80, 130, "heroes"),
		_make_unit("seraphine", "Seraphine", UnitData.Element.LIGHT, "Support", UnitData.Rarity.SSR, 1100, 225, 110, 115, "heroes"),
		_make_unit("verdant", "Verdant", UnitData.Element.NATURE, "Healer", UnitData.Rarity.SR, 1150, 195, 120, 100, "heroes"),
		_make_unit("raiden", "Raiden", UnitData.Element.LIGHTNING, "Fighter", UnitData.Rarity.SSR, 1220, 305, 115, 120, "heroes"),
		_make_unit("aegis", "Aegis", UnitData.Element.LIGHT, "Tank", UnitData.Rarity.SR, 1650, 185, 195, 85, "heroes"),
		_make_unit("sylva", "Sylva", UnitData.Element.NATURE, "Ranged", UnitData.Rarity.SR, 960, 275, 90, 118, "heroes"),
		_make_unit("morvath", "Morvath", UnitData.Element.DARK, "Mage", UnitData.Rarity.SSR, 1000, 315, 85, 98, "heroes"),
		_make_unit("kael", "Kael", UnitData.Element.FIRE, "Fighter", UnitData.Rarity.R, 1180, 240, 115, 102, "heroes"),
	]


static func get_default_player_team() -> Array[UnitData]:
	var heroes: Dictionary[String, UnitData] = {}
	for hero in get_all_heroes():
		heroes[hero.id] = hero
	return [
		heroes["aegis"], heroes["ignis"],
		heroes["lunaria"], heroes["noctis"], heroes["seraphine"],
	]


static func get_default_enemy_team() -> Array[UnitData]:
	return [
		_make_unit("dark_knight", "Dark Knight", UnitData.Element.DARK, "Tank", UnitData.Rarity.SR, 1400, 190, 155, 88, "enemies"),
		_make_unit("flame_golem", "Flame Golem", UnitData.Element.FIRE, "Fighter", UnitData.Rarity.SR, 1180, 275, 110, 92, "enemies"),
		_make_unit("dark_wolf", "Dark Wolf", UnitData.Element.DARK, "Assassin", UnitData.Rarity.SR, 900, 300, 80, 125, "enemies"),
		_make_unit("shadow_mage", "Shadow Mage", UnitData.Element.DARK, "Mage", UnitData.Rarity.SR, 900, 295, 80, 101, "enemies"),
		_make_unit("frost_archer", "Frost Archer", UnitData.Element.ICE, "Ranged", UnitData.Rarity.SR, 920, 260, 85, 112, "enemies"),
	]
