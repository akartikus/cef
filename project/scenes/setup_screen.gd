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
		var level := LEVELS[i]
		var chosen: bool = Settings.read("level") == level
		var rect := Rect2(75, 355 + i * 84 + shift, 240, 73)
		var name := "blank-yellow" if chosen else "blank-cream"
		Kit.button(content, name, rect, Kit.texts["level_" + level], _choose.bind("level", level))
		Kit.label(content, Kit.texts["level_" + level],
				Rect2(rect.position, rect.size - Vector2(0, 8)), 24)
	Kit.button(content, "start", Rect2(65, 660 + shift, 260, 79), "Commencer",
			go.emit.bind("table"))


func _choose(key: String, value: Variant) -> void:
	Settings.write(key, value)
	_place()
