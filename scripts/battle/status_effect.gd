class_name StatusEffect
extends RefCounted

const SkillData = preload("res://scripts/heroes/skill_data.gd")

const _NAMES: Array[String] = ["None", "Burn", "Freeze", "Poison", "Shield", "Heal", "Stun", "Rage"]
const _SHORT: Array[String] = ["", "BRN", "FRZ", "PSN", "SHD", "HEL", "STN", "RGE"]
const _COLORS: Array[Color] = [
	Color.WHITE, Color("ff914d"), Color("80eaff"), Color("c792ff"),
	Color("82aaff"), Color("65ef98"), Color("ffdc59"), Color("ff668e"),
]

var type: SkillData.StatusType
var duration: int
var power: float
var source_atk: int
var source_name: String


func _init(
	p_type: SkillData.StatusType, p_duration: int, p_power: float = 0.0,
	p_source_atk: int = 0, p_source_name: String = ""
) -> void:
	type = p_type
	duration = p_duration
	power = p_power
	source_atk = p_source_atk
	source_name = p_source_name


static func get_status_name(t: SkillData.StatusType) -> String:
	return _NAMES[t]


static func get_status_short(t: SkillData.StatusType) -> String:
	return _SHORT[t]


static func get_status_color(t: SkillData.StatusType) -> Color:
	return _COLORS[t]


static func is_crowd_control(t: SkillData.StatusType) -> bool:
	return t == SkillData.StatusType.FREEZE or t == SkillData.StatusType.STUN


static func is_dot(t: SkillData.StatusType) -> bool:
	return t == SkillData.StatusType.BURN or t == SkillData.StatusType.POISON
