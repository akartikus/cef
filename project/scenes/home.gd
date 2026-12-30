extends "res://scenes/screen.gd"


func _init() -> void:
	_paper = "yellow"


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().quit()


func _draw_screen(height: float) -> void:
	# Extra height is shared above and below the middle of the screen.
	var shift := (height - 844.0) / 2.0
	Kit.button(content, "round-settings", Rect2(330, 14, 46, 49), "Réglages",
			go.emit.bind("settings"))
	Kit.frame(content, "interface/label-cream.png", Rect2(60, 140 + shift, 270, 112), 80)
	Kit.image(content, "logo/title-only.png", Rect2(82, 150 + shift, 226, 92))
	Kit.label(content, Kit.texts["tagline"], Rect2(20, 285 + shift, 350, 50), 18)
	var runaway := Kit.image(content, "logo/runaway.png", Rect2(75, 345 + shift, 210, 160))
	Anim.slide(runaway, Vector2(-240, runaway.position.y), 0.7)
	# The choice that works comes first. Yellow: purple belongs to "Demander".
	Kit.button(content, "blank-yellow", Rect2(65, 530 + shift, 260, 74), Kit.texts["solo"],
			go.emit.bind("setup"))
	Kit.label(content, Kit.texts["solo"], Rect2(65, 530 + shift, 260, 68), 24)
	Kit.soft_button(content, "online", Rect2(65, 615 + shift, 260, 74),
			Kit.texts["online_title"], "", go.emit.bind("online"))
	Kit.button(content, "rules", Rect2(65, 700 + shift, 260, 74), "Règles du jeu",
			go.emit.bind("rules"))
