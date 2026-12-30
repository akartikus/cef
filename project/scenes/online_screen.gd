extends "res://scenes/screen.gd"
## Before playing online: a first name, a sock, then a new game or a code.

const Settings := preload("res://scenes/components/settings.gd")
const Sheet := preload("res://scenes/components/sheet.gd")
const AVATARS: Array[String] = ["night", "snack", "sport", "flowers", "stripes", "double-knot"]
const CODE_LENGTH := 6

var online: Node
var _code := ""
var _message := ""


func _ready() -> void:
	super()
	online.notice.connect(_tell)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go.emit("home")


func _draw_screen(_height: float) -> void:
	Kit.button(content, "round-back", Rect2(10, 8, 44, 47), "Retour", go.emit.bind("home"))
	Kit.label(content, Kit.text("online_title"), Rect2(60, 8, 270, 47),
			Sheet.size_of("title"))
	var name_field := _field(Rect2(65, 78, 260, 56), Kit.text("your_name"),
			str(Settings.read("name")), 12)
	name_field.text_changed.connect(func(value: String) -> void:
		Settings.write("name", value))
	Kit.label(content, Kit.text("choose_avatar"), Rect2(20, 146, 350, 28),
			Sheet.size_of("minimum"))
	for i in AVATARS.size():
		_avatar(AVATARS[i], Rect2(23 + i * 58, 180, 54, 54))
	Kit.soft_button(content, "create", Rect2(65, 254, 260, 66), Kit.text("create_game"), "",
			_create, true, Kit.color("primary"))
	Kit.label(content, Kit.text("or_join"), Rect2(20, 346, 350, 32), Sheet.size_of("minimum"))
	var code_field := _field(Rect2(65, 386, 260, 56), Kit.text("enter_code"), _code, CODE_LENGTH)
	code_field.text_changed.connect(func(value: String) -> void:
		var caret := code_field.caret_column
		_code = value.to_upper()
		code_field.text = _code
		code_field.caret_column = caret)
	Kit.soft_button(content, "join", Rect2(65, 454, 260, 66), Kit.text("join_game"), "", _join)
	var saved: String = online.saved_code()
	if not saved.is_empty():
		Kit.soft_button(content, "resume", Rect2(65, 540, 260, 66), Kit.text("resume_game"), "",
				func() -> void:
					_tell(Kit.text("connecting"))
					online.resume_saved())
	if not _message.is_empty():
		Sheet.build(content, "message", Vector2(195, 624),
				[{"text": _message, "role": "text"}], "", true)


func _field(rect: Rect2, hint: String, value: String, length: int) -> LineEdit:
	Sheet.surface(content, "message", rect)
	var made := LineEdit.new()
	made.text = value
	made.placeholder_text = hint
	made.max_length = length
	made.alignment = HORIZONTAL_ALIGNMENT_CENTER
	for state: String in ["normal", "focus", "read_only"]:
		made.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	made.add_theme_color_override("font_color", Kit.color("ink"))
	made.add_theme_color_override("caret_color", Kit.color("ink"))
	made.add_theme_color_override("font_placeholder_color", Color(Kit.color("ink"), 0.5))
	made.add_theme_font_size_override("font_size", Sheet.size_of("subtitle"))
	made.position = rect.position + Vector2(12, 4)
	made.size = rect.size - Vector2(24, 8)
	content.add_child(made)
	return made


## The chosen sock sits on a yellow disc.
func _avatar(id: String, rect: Rect2) -> void:
	if str(Settings.read("avatar")) == id:
		Kit.panel(content, rect, Kit.color("primary"))
	var made := TextureButton.new()
	made.texture_normal = Kit.texture("avatars/%s.png" % id)
	made.ignore_texture_size = true
	made.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	made.position = rect.position + Vector2(4, 4)
	made.size = rect.size - Vector2(8, 8)
	made.focus_mode = Control.FOCUS_NONE
	made.pressed.connect(func() -> void:
		Settings.write("avatar", id)
		_place())
	content.add_child(made)


func _create() -> void:
	var player_name := str(Settings.read("name")).strip_edges()
	if player_name.is_empty():
		_tell(Kit.text("need_name"))
		return
	_tell(Kit.text("connecting"))
	online.create(player_name, str(Settings.read("avatar")))


func _join() -> void:
	var player_name := str(Settings.read("name")).strip_edges()
	if player_name.is_empty():
		_tell(Kit.text("need_name"))
	elif _code.strip_edges().length() != CODE_LENGTH:
		_tell(Kit.text("need_code"))
	else:
		_tell(Kit.text("connecting"))
		online.join(_code.strip_edges(), player_name, str(Settings.read("avatar")))


func _tell(value: String) -> void:
	_message = value
	_place()
