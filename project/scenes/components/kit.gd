extends RefCounted
## Small builders for the images, texts and buttons of the kit.
## Sizes are in points of the mockups (390 x 844).

static var style: Dictionary = _json("style")
static var texts: Dictionary = _json("texts-fr")


static func _json(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % name))


static func text(key: String, values: Dictionary = {}) -> String:
	return str(texts[key]).format(values)


static func color(name: String) -> Color:
	return Color(style["colors"][name])


## A colour of a group of data/style.json, such as the colour of an action.
static func color_of(group: String, name: String) -> Color:
	return Color(style["colors"][group][name])


static func seconds(key: String) -> float:
	return style["durations_ms"][key] / 1000.0


static func texture(path: String) -> Texture2D:
	return load("res://images/" + path)


static func theme() -> Theme:
	var made := Theme.new()
	made.default_font = load("res://" + style["font"]["file"])
	made.default_font_size = int(style["font"]["text"])
	made.set_color("font_color", "Label", color("ink"))
	return made


static func image(parent: Control, path: String, rect: Rect2) -> TextureRect:
	var made := TextureRect.new()
	made.texture = texture(path)
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.position = rect.position
	made.size = rect.size
	parent.add_child(made)
	return made


static func label(parent: Control, value: String, rect: Rect2, size: int = 0,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var made := Label.new()
	made.horizontal_alignment = align
	made.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if size > 0:
		made.add_theme_font_size_override("font_size", size)
	# Order matters: wrap, then size, then text. Otherwise the label grows too wide or too tall.
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(made)
	made.position = rect.position
	made.size = rect.size
	made.text = value
	return made


## A button of the kit: images/buttons/<name>-normal, -appuye and -inactif.
static func button(parent: Control, name: String, rect: Rect2, spoken: String,
		on_press: Callable, enabled: bool = true) -> TextureButton:
	var made := TextureButton.new()
	made.name = name
	made.ignore_texture_size = true
	made.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	made.texture_normal = texture("buttons/%s-normal.png" % name)
	made.texture_pressed = texture("buttons/%s-pressed.png" % name)
	var off := "res://images/buttons/%s-disabled.png" % name
	if ResourceLoader.exists(off):
		made.texture_disabled = load(off)
	made.disabled = not enabled
	made.focus_mode = Control.FOCUS_NONE
	made.accessibility_name = spoken
	made.position = rect.position
	made.size = rect.size
	made.pressed.connect(on_press)
	parent.add_child(made)
	return made


## A stretched frame. The image is drawn smaller than its pixels so corners stay small.
## Use a larger shrink for tiny frames, so the margins still fit.
static func frame(parent: Control, path: String, rect: Rect2, margin: int,
		shrink: float = 3.0) -> NinePatchRect:
	var made := NinePatchRect.new()
	made.texture = texture(path)
	made.patch_margin_left = margin
	made.patch_margin_top = margin
	made.patch_margin_right = margin
	made.patch_margin_bottom = margin
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.position = rect.position
	made.size = rect.size * shrink
	made.scale = Vector2.ONE / shrink
	parent.add_child(made)
	return made


## A flat box of one colour, without the heavy drawn border.
static func box(fill: Color, border: int = 0, radius: int = 14) -> StyleBoxFlat:
	var made := StyleBoxFlat.new()
	made.bg_color = fill
	made.border_color = Color(color("ink"), 0.55)
	made.set_border_width_all(border)
	made.set_corner_radius_all(radius)
	return made


static func panel(parent: Control, rect: Rect2, fill: Color) -> Panel:
	var made := Panel.new()
	made.add_theme_stylebox_override("panel", box(fill))
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.position = rect.position
	made.size = rect.size
	parent.add_child(made)
	return made


## A quiet button: the cream paper of the kit, an optional icon above its text.
static func soft_button(parent: Control, name: String, rect: Rect2, value: String, icon: String,
		on_press: Callable, enabled: bool = true, tint: Color = Color.WHITE) -> Button:
	var made := Button.new()
	made.name = name
	made.focus_mode = Control.FOCUS_NONE
	made.accessibility_name = value
	made.disabled = not enabled
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		made.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	made.position = rect.position
	made.size = rect.size
	made.pressed.connect(on_press)
	parent.add_child(made)
	# Small buttons have their own narrow drawing: stretching the wide one makes the lines wobble
	# too much, and repeating a part of it leaves a seam.
	var suffix := "-narrow" if rect.size.x < 100.0 else ""
	var up := "buttons/%s%s.png" % ["blank-cream-normal" if enabled else "blank-disabled", suffix]
	var down := "buttons/blank-cream-pressed%s.png" % suffix
	var paper := frame(made, up, Rect2(Vector2.ZERO, rect.size), 90, 5.5)
	paper.modulate = Color(tint, 1.0 if enabled else 0.45)
	made.button_down.connect(func() -> void:
		paper.texture = texture(down))
	made.button_up.connect(func() -> void: paper.texture = texture(up))
	var text_area := Rect2(2, 0, rect.size.x - 4, rect.size.y - 8)
	if not icon.is_empty():
		var picture := image(made, icon, Rect2(rect.size.x / 2.0 - 17, 8, 34, 34))
		picture.modulate.a = 1.0 if enabled else 0.35
		text_area = Rect2(2, 40, rect.size.x - 4, rect.size.y - 50)
	# A wide button has room for a larger text.
	var text_label := label(made, value, text_area, int(style["font"]["subtitle" if rect.size.x >= 200.0 else "minimum"]))
	text_label.add_theme_constant_override("line_spacing", -4)
	text_label.modulate.a = 1.0 if enabled else 0.6
	return made
