extends Control
## Base of the home and rules screens: a tiled paper and a column 390 points wide,
## placed inside the safe area of the phone.

const Kit := preload("res://scenes/components/kit.gd")
const Anim := preload("res://scenes/components/anim.gd")
const Audio := preload("res://scenes/components/audio.gd")

## Sent with "home", "rules" or "table".
signal go(screen: String)

var content := Control.new()
var _paper := "cream"
var _background := TextureRect.new()


func _ready() -> void:
	theme = Kit.theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_background.texture = Kit.texture("backgrounds/paper-%s.png" % _paper)
	_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background.stretch_mode = TextureRect.STRETCH_TILE
	_background.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_background.scale = Vector2.ONE * 0.25
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_background)
	add_child(content)
	resized.connect(_place)
	_place()


func _place() -> void:
	_background.size = size * 4.0
	var area := Rect2(Vector2.ZERO, size)
	if OS.has_feature("mobile"):
		var screen := Vector2(DisplayServer.screen_get_size())
		var safe := Rect2(DisplayServer.get_display_safe_area())
		if screen.x > 0 and screen.y > 0 and safe.has_area():
			area = Rect2(safe.position * size / screen, safe.size * size / screen)
	content.position = Vector2(area.get_center().x - 195.0, area.position.y).round()
	content.size = Vector2(390, area.size.y)
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	_draw_screen(area.size.y)


## Builds the screen, for the given usable height.
func _draw_screen(_height: float) -> void:
	pass
