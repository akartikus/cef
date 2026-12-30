extends "res://scenes/screen.gd"
## The rules of the game, one panel per part. The texts come from data/texts-fr.json.

const TEXT_WIDTH := 316.0
const TEXT_SIZE := 20


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go.emit("home")


func _draw_screen(height: float) -> void:
	Kit.button(content, "round-back", Rect2(10, 8, 44, 47), "Retour", go.emit.bind("home"))
	Kit.label(content, "Règles du jeu", Rect2(60, 8, 270, 47), 28)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(0, 64)
	scroll.size = Vector2(390, height - 64)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	content.add_child(scroll)
	var page := Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(page)
	var font := get_theme_default_font()
	var y := 8.0
	for part: Dictionary in Kit.texts["rules"]:
		var value: String = "\n\n".join(PackedStringArray(part["lines"]))
		var text_height := font.get_multiline_string_size(value, HORIZONTAL_ALIGNMENT_LEFT,
				TEXT_WIDTH, TEXT_SIZE).y
		# The measure ignores the space the label leaves between lines.
		text_height += text_height / font.get_height(TEXT_SIZE) * 3.0 + 8.0
		# The large panel is deformed when it is small.
		var panel := "panel" if text_height > 110.0 else "label-cream"
		Kit.frame(page, "interface/%s.png" % panel, Rect2(12, y + 22, 366, text_height + 70),
				90 if panel == "panel" else 80, 4.0)
		Kit.frame(page, "interface/label-cream.png", Rect2(70, y, 250, 46), 80, 4.0)
		Kit.label(page, part["title"], Rect2(70, y + 2, 250, 44), 24)
		Kit.label(page, value, Rect2(37, y + 58, TEXT_WIDTH, text_height), TEXT_SIZE,
				HORIZONTAL_ALIGNMENT_LEFT)
		y += text_height + 104.0
	page.custom_minimum_size = Vector2(390, y + 20.0)
