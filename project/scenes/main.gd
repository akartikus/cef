extends Control
## Shows one screen at a time and keeps the sounds running between them.

const Audio := preload("res://scenes/components/audio.gd")
const Online := preload("res://referee/online_referee.gd")
const Tutorial := preload("res://referee/tutorial_referee.gd")
const SCREENS := {
	"home": preload("res://scenes/home.gd"),
	"rules": preload("res://scenes/rules_screen.gd"),
	"setup": preload("res://scenes/setup_screen.gd"),
	"settings": preload("res://scenes/settings_screen.gd"),
	"table": preload("res://scenes/table.gd"),
	"online": preload("res://scenes/online_screen.gd"),
	"lobby": preload("res://scenes/lobby_screen.gd"),
	"online_table": preload("res://scenes/table.gd"),
	"tutorial": preload("res://scenes/table.gd"),
}

var _current: Control
var _name := ""
## The link with the server outlives the screens.
var online := Online.new()


func _ready() -> void:
	var audio := Audio.new()
	# The music goes on while the help pauses the game.
	audio.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(audio)
	add_child(online)
	online.lobby_changed.connect(func() -> void:
		if _name != "lobby":
			show_screen("lobby"))
	online.game_started.connect(func() -> void:
		if _name != "online_table":
			show_screen("online_table"), CONNECT_DEFERRED)
	show_screen("home")


func show_screen(name: String) -> void:
	if _current != null:
		_current.queue_free()
	# Going home leaves the online game.
	if name == "home":
		online.quit()
	_name = name
	_current = SCREENS[name].new()
	if name in ["online", "lobby"]:
		_current.online = online
	elif name == "online_table":
		_current.referee = online
	elif name == "tutorial":
		_current.referee = Tutorial.new()
	_current.set_anchors_preset(Control.PRESET_FULL_RECT)
	_current.go.connect(show_screen, CONNECT_DEFERRED)
	add_child(_current)
