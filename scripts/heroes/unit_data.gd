class_name UnitData
extends Resource

const SkillData = preload("res://scripts/heroes/skill_data.gd")

enum Element {
	FIRE,
	ICE,
	NATURE,
	LIGHTNING,
	LIGHT,
	DARK,
}

enum Rarity {
	R,
	SR,
	SSR,
}

@export var id: String = ""
@export var unit_name: String = "Ignis"
@export var element: Element = Element.FIRE
@export var role: String = "Fighter"
@export var rarity: Rarity = Rarity.SSR

@export_group("Base Stats")
@export var max_hp: int = 1200
@export var atk: int = 300
@export var def: int = 100
@export var spd: int = 110

@export_group("Visuals")
@export var sprite_texture: Texture2D
@export var art_faces_left: bool = false

@export_group("Skills")
@export var basic_skill: SkillData
@export var active_skill: SkillData
@export var passive_skill: SkillData
@export var ultimate_skill: SkillData


static func get_element_name(el: Element) -> String:
	match el:
		Element.FIRE:
			return "Fire"
		Element.ICE:
			return "Ice"
		Element.NATURE:
			return "Nature"
		Element.LIGHTNING:
			return "Lightning"
		Element.LIGHT:
			return "Light"
		Element.DARK:
			return "Dark"
	return "Unknown"


static func get_element_color(el: Element) -> Color:
	match el:
		Element.FIRE:
			return Color(0.95, 0.35, 0.22)
		Element.ICE:
			return Color(0.32, 0.78, 0.98)
		Element.NATURE:
			return Color(0.30, 0.80, 0.42)
		Element.LIGHTNING:
			return Color(0.98, 0.84, 0.22)
		Element.LIGHT:
			return Color(1.0, 0.94, 0.65)
		Element.DARK:
			return Color(0.62, 0.34, 0.88)
	return Color.WHITE
