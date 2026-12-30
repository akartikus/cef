extends RefCounted
## The one shape of every message and dialog: the hand drawn cream paper, the same
## margins, the same text sizes. Its height follows what it holds.

const Kit := preload("res://scenes/components/kit.gd")
const Card := preload("res://scenes/components/card.gd")

## "message": tells what happens. "dialog": asks for an answer.
const KINDS := {
	"message": {"image": "label-cream", "margin": 80, "width": 358.0,
			"pad": Vector2(24, 16), "gap": 2.0},
	"dialog": {"image": "panel", "margin": 90, "width": 326.0,
			"pad": Vector2(24, 24), "gap": 12.0},
}
## Keeps the drawn line as thick as the one of the buttons.
const SHRINK := 4.0
const ICON := 44.0
const ICON_GAP := 12.0
const BUTTON_HEIGHT := 60.0


## Parts are stacked and centred. Each one is one of:
##   {"text": String, "role": "title" | "subtitle" | "text" | "minimum" | "display",
##    "color": Color (optional)}
##   {"button": name, "label": String, "press": Callable, "primary": bool, "enabled": bool}
##   {"node": Control}  a node whose size on screen is set in "size": Vector2
## "icon" (an image path) stands on the left of the parts, for messages.
## "at" is the point of the screen the sheet is centred on; "from_top" reads its y as
## the top edge instead. The returned node holds the whole sheet.
static func build(parent: Control, kind: String, at: Vector2, parts: Array,
		icon: String = "", from_top: bool = false) -> Control:
	var look: Dictionary = KINDS[kind]
	var width: float = look["width"]
	var pad: Vector2 = look["pad"]
	var side := 0.0 if icon.is_empty() else ICON + ICON_GAP
	var inner := width - pad.x * 2.0 - side
	var font := parent.get_theme_default_font()
	var heights: Array[float] = []
	var widths: Array[float] = []
	var total := 0.0
	for part: Dictionary in parts:
		var tall := BUTTON_HEIGHT
		var wide := inner
		if part.has("text"):
			tall = font.get_multiline_string_size(part["text"], HORIZONTAL_ALIGNMENT_CENTER,
					inner, size_of(part["role"])).y
			wide = _balanced(font, part["text"], inner, size_of(part["role"]))
		elif part.has("node"):
			tall = part["size"].y
		heights.append(tall)
		widths.append(wide)
		total += tall
	total += look["gap"] * maxi(0, parts.size() - 1)
	# A short text stays centred next to a taller icon.
	var shift := 0.0
	if not icon.is_empty():
		shift = maxf(0.0, (ICON - total) / 2.0)
		total = maxf(total, ICON)
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size = Vector2(width, total + pad.y * 2.0)
	box.position = Vector2(at.x - width / 2.0,
			at.y if from_top else at.y - box.size.y / 2.0).round()
	parent.add_child(box)
	surface(box, kind, Rect2(Vector2.ZERO, box.size))
	if not icon.is_empty():
		Kit.image(box, icon, Rect2(pad.x, (box.size.y - ICON) / 2.0, ICON, ICON))
	var y := pad.y + shift
	for i in parts.size():
		var part: Dictionary = parts[i]
		var area := Rect2(pad.x + side, y, inner, heights[i])
		if part.has("text"):
			_text(box, part, area.grow_individual(
					-(inner - widths[i]) / 2.0, 0, -(inner - widths[i]) / 2.0, 0))
		elif part.has("node"):
			var node: Control = part["node"]
			box.add_child(node)
			node.position = Vector2(area.get_center().x - part["size"].x / 2.0, y)
		else:
			var tint := Kit.color("primary") if part.get("primary", false) else Color.WHITE
			Kit.soft_button(box, part["button"], area, part["label"], "", part["press"],
					part.get("enabled", true), tint)
		y += heights[i] + look["gap"]
	return box


## The paper alone, for a dialog that lays out its own content.
static func surface(parent: Control, kind: String, rect: Rect2) -> void:
	var look: Dictionary = KINDS[kind]
	Kit.frame(parent, "interface/%s.png" % look["image"], rect, look["margin"], SHRINK)


static func size_of(role: String) -> int:
	return int(Kit.style["font"][role])


## The narrowest width that keeps the same number of lines, so that no line is left
## with a single word.
static func _balanced(font: Font, value: String, width: float, size: int) -> float:
	var tall := font.get_multiline_string_size(value, HORIZONTAL_ALIGNMENT_CENTER, width, size).y
	if tall <= font.get_height(size):
		return width
	var wide := width
	while wide > width / 2.0 and font.get_multiline_string_size(value,
			HORIZONTAL_ALIGNMENT_CENTER, wide - 8.0, size).y <= tall:
		wide -= 8.0
	return wide


static func _text(parent: Control, part: Dictionary, area: Rect2) -> void:
	var label := Kit.label(parent, part["text"], area, size_of(part["role"]))
	label.add_theme_constant_override("line_spacing", 0)
	if part.has("color"):
		var color: Color = part["color"]
		label.add_theme_color_override("font_color", color)
		# The font has no bold: an outline of the same colour thickens the letters.
		label.add_theme_color_override("font_outline_color", color)
		label.add_theme_constant_override("outline_size", 3)
