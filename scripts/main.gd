extends Control

const BATTLE_SCENE: PackedScene = preload("res://scenes/battle/battle.tscn")


func _ready() -> void:
	var battle := BATTLE_SCENE.instantiate() as Control
	add_child(battle)
	battle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
