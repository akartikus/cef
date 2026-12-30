extends "res://scenes/screen.gd"

const Settings := preload("res://scenes/components/settings.gd")
const SWITCHES: Array[String] = ["sound", "music", "vibration", "less_motion"]


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go.emit("home")


func _draw_screen(_height: float) -> void:
	Kit.button(content, "round-back", Rect2(10, 8, 44, 47), "Retour", go.emit.bind("home"))
	Kit.label(content, Kit.texts["settings"], Rect2(60, 8, 270, 47), 28)
	for i in SWITCHES.size():
		var key := SWITCHES[i]
		var y := 100.0 + i * 76.0
		Kit.panel(content, Rect2(16, y, 358, 64), Kit.color("seat"))
		Kit.label(content, Kit.texts[key], Rect2(34, y, 240, 64), 20, HORIZONTAL_ALIGNMENT_LEFT)
		var on: bool = Settings.read(key)
		var switch := TextureButton.new()
		switch.texture_normal = Kit.texture("interface/switch-%s.png" % ("on" if on else "off"))
		switch.ignore_texture_size = true
		switch.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		switch.position = Vector2(282, y + 10)
		switch.size = Vector2(76, 44)
		switch.focus_mode = Control.FOCUS_NONE
		switch.accessibility_name = Kit.texts[key]
		switch.pressed.connect(_toggle.bind(key))
		content.add_child(switch)


func _toggle(key: String) -> void:
	Settings.write(key, not Settings.read(key))
	Audio.update_music()
	_place()
