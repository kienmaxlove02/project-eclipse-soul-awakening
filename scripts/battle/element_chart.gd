class_name ElementChart
extends RefCounted


static func get_multiplier(attacker_el: UnitData.Element, defender_el: UnitData.Element) -> float:
	match [attacker_el, defender_el]:
		[UnitData.Element.FIRE, UnitData.Element.NATURE], [UnitData.Element.NATURE, UnitData.Element.ICE], [UnitData.Element.ICE, UnitData.Element.FIRE]:
			return 1.25
		[UnitData.Element.LIGHTNING, UnitData.Element.ICE]:
			return 1.25
		[UnitData.Element.LIGHT, UnitData.Element.DARK], [UnitData.Element.DARK, UnitData.Element.LIGHT]:
			return 1.25
		[UnitData.Element.FIRE, UnitData.Element.ICE], [UnitData.Element.NATURE, UnitData.Element.FIRE], [UnitData.Element.ICE, UnitData.Element.NATURE]:
			return 0.85
	return 1.0


static func get_relation_tag(multiplier: float) -> String:
	if multiplier > 1.0:
		return "KHAC HE"
	if multiplier < 1.0:
		return "BI KHAC"
	return ""


static func calculate_damage(
	atk: int, def: int, skill_multiplier: float,
	attacker_el: UnitData.Element, defender_el: UnitData.Element
) -> Dictionary:
	var mult := ElementChart.get_multiplier(attacker_el, defender_el)
	var raw := float(atk) * skill_multiplier * 100.0 / (100.0 + float(def)) * mult
	var damage := maxi(int(round(raw)), 1)
	return {"damage": damage, "multiplier": mult, "tag": get_relation_tag(mult)}
