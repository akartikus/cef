extends "res://scenes/screen.gd"
## Before playing alone: how many players, and how strong the robots are.

const Settings := preload("res://scenes/components/settings.gd")
const Rules := preload("res://rules/rule_values.gd")
const LEVELS: Array[String] = ["easy", "medium", "hard"]


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go.emit("home")


func _draw_screen(height: float) -> void:
	var shift := (height - 844.0) / 2.0
	Kit.button(content, "round-back", Rect2(10, 8, 44, 47), "Retour", go.emit.bind("home"))
	Kit.label(content, Kit.texts["solo"], Rect2(60, 8, 270, 47), 28)
	Kit.label(content, Kit.texts["players_question"], Rect2(20, 120 + shift, 350, 40), 24)
	var count: int = Settings.read("players")
	Kit.button(content, "round-minus", Rect2(75, 180 + shift, 56, 60), "Moins",
			_choose.bind("players", maxi(Rules.MIN_PLAYERS, count - 1)))
	Kit.label(content, str(count), Rect2(135, 175 + shift, 120, 68), 56)
	Kit.button(content, "round-plus", Rect2(259, 180 + shift, 56, 60), "Plus",
			_choose.bind("players", mini(Rules.MAX_PLAYERS, count + 1)))
	Kit.label(content, Kit.texts["level_title"], Rect2(20, 300 + shift, 350, 40), 24)
	for i in LEVELS.size():
		_level(LEVELS[i], Rect2(16 + i * 122, 352 + shift, 114, 60))
	Kit.soft_button(content, "start", Rect2(55, 660 + shift, 280, 76), Kit.text("start_game"), "",
			go.emit.bind("table"), true, Kit.color("primary"))


## A choice is a flat tile, lit when chosen: the drawn buttons are kept for actions.
func _level(level: String, rect: Rect2) -> void:
	var chosen: bool = Settings.read("level") == level
	var fill := Kit.color("seat_active" if chosen else "seat")
	var box := Kit.box(fill, 2 if chosen else 0)
	var made := Button.new()
	made.name = "level_" + level
	made.focus_mode = Control.FOCUS_NONE
	made.text = Kit.texts["level_" + level]
	for state: String in ["normal", "hover", "pressed", "focus"]:
		made.add_theme_stylebox_override(state, box)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		made.add_theme_color_override(state, Kit.color("ink"))
	made.position = rect.position
	made.size = rect.size
	made.pressed.connect(_choose.bind("level", level))
	content.add_child(made)


func _choose(key: String, value: Variant) -> void:
	Settings.write(key, value)
	_place()
