extends Control

const SCREENS: Dictionary[String, PackedScene] = {
	"lobby": preload("res://scenes/lobby/lobby_screen.tscn"),
	"campaign": preload("res://scenes/campaign/campaign_screen.tscn"),
	"battle": preload("res://scenes/battle/battle.tscn"),
	"heroes": preload("res://scenes/heroes/hero_screen.tscn"),
	"summon": preload("res://scenes/summon/summon_screen.tscn"),
}

var current_screen_name: String
var _screen: Control


func _ready() -> void:
	get_tree().quit_on_go_back = false
	GameManager.scene_requested.connect(_navigate)
	_navigate("lobby")


func _navigate(screen_name: String, payload: Dictionary = {}) -> void:
	if not SCREENS.has(screen_name):
		return
	if _screen:
		remove_child(_screen)
		_screen.queue_free()
	current_screen_name = screen_name
	_screen = SCREENS[screen_name].instantiate() as Control
	if _screen is BattleManager:
		_screen.configure_stage(payload.get("stage_id", GameManager.active_stage_id))
	add_child(_screen)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		if current_screen_name == "battle":
			GameManager.navigate_to("campaign")
		elif current_screen_name != "lobby":
			GameManager.navigate_to("lobby")
