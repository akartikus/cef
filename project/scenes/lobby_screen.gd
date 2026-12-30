extends "res://scenes/screen.gd"
## The players of a game before it starts, and the code that brings friends in.

const Sheet := preload("res://scenes/components/sheet.gd")
const Rules := preload("res://rules/rule_values.gd")

var online: Node
var _message := ""


func _ready() -> void:
	super()
	online.lobby_changed.connect(_place)
	online.notice.connect(func(value: String) -> void:
		_message = value
		_place())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go.emit("home")


func _draw_screen(height: float) -> void:
	Kit.button(content, "round-back", Rect2(10, 8, 44, 47), "Retour", go.emit.bind("home"))
	Kit.label(content, Kit.text("lobby_title"), Rect2(60, 8, 270, 47), Sheet.size_of("title"))
	Sheet.surface(content, "message", Rect2(65, 72, 260, 76))
	Kit.label(content, " ".join(online.code.split()), Rect2(65, 72, 260, 76),
			Sheet.size_of("display"))
	Kit.label(content, Kit.text("game_code"), Rect2(16, 154, 358, 28),
			Sheet.size_of("minimum"))
	Kit.soft_button(content, "copy", Rect2(95, 190, 200, 52), Kit.text("copy_code"), "",
			func() -> void:
				DisplayServer.clipboard_set(online.code)
				_message = Kit.text("code_copied")
				_place())
	for i in Rules.MAX_PLAYERS:
		_draw_player(i, 262.0 + i * 62.0)
	var bottom := height - 90.0
	if not _message.is_empty():
		Kit.label(content, _message, Rect2(16, bottom - 40, 358, 32), Sheet.size_of("minimum"))
	if online.host:
		Kit.soft_button(content, "start", Rect2(65, bottom, 260, 70), Kit.text("start_game"), "",
				online.start_game, online.players.size() >= Rules.MIN_PLAYERS,
				Kit.color("primary"))
	else:
		Kit.label(content, Kit.text("waiting_host"), Rect2(30, bottom, 330, 70),
				Sheet.size_of("text"))


func _draw_player(index: int, y: float) -> void:
	Kit.panel(content, Rect2(16, y, 358, 56), Kit.color("seat"))
	if index >= online.players.size():
		var free := Kit.label(content, Kit.text("free_seat"), Rect2(92, y, 200, 56),
				Sheet.size_of("text"), HORIZONTAL_ALIGNMENT_LEFT)
		free.modulate.a = 0.45
		return
	var player: Dictionary = online.players[index]
	var mine: bool = index == online.seat
	Kit.image(content, "avatars/%s.png" % player["avatar"], Rect2(30, y + 6, 44, 44))
	Kit.label(content, "Toi" if mine else str(player["name"]), Rect2(92, y, 190, 56),
			Sheet.size_of("text"), HORIZONTAL_ALIGNMENT_LEFT)
	Kit.label(content, Kit.text("ready_player" if player["connected"] else "away_player"),
			Rect2(280, y, 80, 56), Sheet.size_of("minimum"))
