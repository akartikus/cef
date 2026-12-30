extends RefCounted
## The move asked by the tutorial, drawn as a row of pictures in the order of the
## touches: a button, a place in a line of socks, a card or a family. The touch to
## make now is lit, the ones already made fade.

const Kit := preload("res://scenes/components/kit.gd")
const Card := preload("res://scenes/components/card.gd")

const HEIGHT := 104.0
const ART_HEIGHT := 72.0
const ARROW_WIDTH := 16.0
const PADDING := 6.0
## One sock of the small line, and the space between two of them.
const SOCK := Vector2(14, 20)
const SOCK_STEP := 16.0
const BUTTON_WIDTH := 96.0
const PICTURE_WIDTH := 64.0


## Each step is {"kind": "button" | "socks" | "card" | "family", "caption": String,
## "color": Color} with: "button": "label"; "socks": "avatar", "places", "count";
## "card" and "family": "image". "current" is the index of the touch to make now.
static func build(steps: Array, current: int) -> Control:
	var row := Control.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var x := 0.0
	for i in steps.size():
		if i > 0:
			var arrow := Kit.label(row, "›", Rect2(x, 0, ARROW_WIDTH, ART_HEIGHT), 28)
			arrow.modulate.a = 0.6
			x += ARROW_WIDTH
		var step: Dictionary = steps[i]
		var width := _width(step)
		var chip := Control.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.position = Vector2(x, 0)
		chip.size = Vector2(width, HEIGHT)
		row.add_child(chip)
		if i == current:
			Kit.panel(chip, Rect2(0, 0, width, HEIGHT), Kit.color("seat_active"))
		_draw(chip, step, width)
		if i < current:
			chip.modulate.a = 0.4
		x += width
	row.size = Vector2(x, HEIGHT)
	return row


static func _width(step: Dictionary) -> float:
	match step["kind"]:
		"button":
			return BUTTON_WIDTH
		"socks":
			return SOCK_STEP * step["count"] + PADDING * 2.0
	return PICTURE_WIDTH


static func _draw(chip: Control, step: Dictionary, width: float) -> void:
	match step["kind"]:
		"button":
			# The button of the screen, in the colour of its action.
			Kit.soft_button(chip, "step", Rect2(2, 12, width - 4, 52), step["label"], "",
					func() -> void: pass, true, step["color"])
			var button: Control = chip.get_child(chip.get_child_count() - 1)
			button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		"socks":
			Kit.image(chip, "avatars/%s.png" % step["avatar"],
					Rect2(width / 2.0 - 15, 4, 30, 30))
			for i in step["count"]:
				var here: bool = i in step["places"]
				var size := SOCK * 1.3 if here else SOCK
				var center := Vector2(PADDING + SOCK_STEP * (i + 0.5), 54)
				var sock := Kit.image(chip, "cards/back-sock.webp",
						Rect2(center - size / 2.0, size))
				sock.material = Card.corners(true)
				if here:
					var edge := Kit.box(Color.TRANSPARENT, 0, 4)
					edge.set_border_width_all(3)
					edge.border_color = step["color"]
					var panel := Panel.new()
					panel.add_theme_stylebox_override("panel", edge)
					panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
					panel.position = sock.position - Vector2(2, 2)
					panel.size = size + Vector2(4, 4)
					chip.add_child(panel)
				else:
					sock.modulate.a = 0.4
		_:
			var picture := Kit.image(chip, step["image"], Rect2(4, 4, width - 8, ART_HEIGHT - 6))
			if step["kind"] == "card":
				picture.material = Card.corners(true)
	if step["kind"] == "family":
		return  # Its picture already bears its name.
	var caption := Kit.label(chip, step["caption"], Rect2(-6, ART_HEIGHT + 2, width + 12, 24),
			int(Kit.style["font"]["minimum"]))
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
