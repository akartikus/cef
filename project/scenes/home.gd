extends "res://scenes/screen.gd"
## The main menu: two ways to play in the middle, and small round buttons for the rest
## at the bottom.

const Sheet := preload("res://scenes/components/sheet.gd")
## Screen, round button, and key of its caption.
const EXTRAS := [
	["tutorial", "round-help", "tutorial"],
	["rules", "round-rules", "rules_title"],
	["settings", "round-settings", "settings"],
]


func _init() -> void:
	_paper = "yellow"


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().quit()


func _draw_screen(height: float) -> void:
	# The title stays near the top, the buttons near the thumb.
	var title := maxf(30.0, (height - 844.0) / 2.0 + 90.0)
	var solo := height - 324.0
	Kit.frame(content, "interface/label-cream.png", Rect2(60, title, 270, 112), 80)
	Kit.image(content, "logo/title-only.png", Rect2(82, title + 10, 226, 92))
	Kit.label(content, Kit.texts["tagline"], Rect2(20, title + 122, 350, 50), 18)
	var tall := minf(200.0, solo - title - 196.0)
	var runaway := Kit.image(content, "logo/runaway.png",
			Rect2(65, (title + 180.0 + solo - tall - 8.0) / 2.0, 250, tall))
	Anim.slide(runaway, Vector2(-270, runaway.position.y), 0.7)
	Kit.soft_button(content, "solo", Rect2(55, solo, 280, 76), Kit.texts["solo"], "",
			go.emit.bind("setup"), true, Kit.color("primary"))
	Kit.soft_button(content, "online", Rect2(55, solo + 88, 280, 76), Kit.texts["online_title"],
			"", go.emit.bind("online"))
	for i in EXTRAS.size():
		var x := 45.0 + i * 110.0
		var caption: String = Kit.texts[EXTRAS[i][2]]
		Kit.button(content, EXTRAS[i][1], Rect2(x + 12, height - 124, 56, 60), caption,
				go.emit.bind(EXTRAS[i][0]))
		Kit.label(content, caption, Rect2(x - 10, height - 62, 100, 28),
				Sheet.size_of("minimum"))
