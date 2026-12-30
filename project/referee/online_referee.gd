extends Node
## The referee on the server. It offers the table the same signal and functions as
## the local referee. The server owns the game: this only sends intentions and hands
## over what it receives, one update at a time.

const Kit := preload("res://scenes/components/kit.gd")

## Sent after every change. The table calls resume() once it has shown it.
signal updated(view: Dictionary, events: Array)
## The lobby changed: players came or went.
signal lobby_changed
## A game is running and no table is shown yet.
signal game_started
## Something to tell the player, such as an error or a player who left.
signal notice(text: String)

const PROTOCOL := 1
const ADDRESS_FILE := "res://server.json"
const SAVE := "user://online.cfg"
const RETRY_SECONDS := 2.0

## Animations play at normal speed, and nothing can stop the other players.
var speed := 1.0
var pausable := false
var code := ""
var seat := 0
var host := false
## Lobby players: {name, avatar, connected}.
var players: Array = []

var _socket: WebSocketPeer
var _first: Dictionary = {}
var _seats: Array[Dictionary] = []
## Views received and not shown yet.
var _queue: Array[Dictionary] = []
var _attached := false
var _table_waiting := false
var _token := ""
var _in_game := false
var _finished := false
var _retry := -1.0
var _turn_left := 0.0
var _turn_end := 0


## True when this phone still has a seat somewhere.
static func saved_code() -> String:
	var file := ConfigFile.new()
	file.load(SAVE)
	return str(file.get_value("game", "code", ""))


func create(player_name: String, avatar: String) -> void:
	_reset()
	_open("new", {"type": "create", "name": player_name, "avatar": avatar})


func join(game_code: String, player_name: String, avatar: String) -> void:
	_reset()
	_open(game_code, {"type": "join", "name": player_name, "avatar": avatar})


## Takes back the seat saved on this phone.
func resume_saved() -> void:
	_reset()
	var file := ConfigFile.new()
	file.load(SAVE)
	code = str(file.get_value("game", "code", ""))
	_token = str(file.get_value("game", "token", ""))
	_open(code, {"type": "rejoin", "token": _token})


## Leaving the lobby or a finished game frees the seat. In a running game it is kept,
## so that the player can come back.
func quit() -> void:
	if _socket != null and (not _in_game or _finished):
		_send_now({"type": "leave"})
		_forget()
	_reset()


func start_game() -> void:
	_send_now({"type": "start"})


# --- What the table calls ---


func seats() -> Array[Dictionary]:
	return _seats


## The table attaches with its first call. Later calls ask for a new game.
func start(_seed_value: int = -1) -> void:
	if _attached:
		start_game()
		return
	_attached = true
	_table_waiting = true
	_deliver.call_deferred()


func detach() -> void:
	_attached = false


func send(action: Dictionary) -> String:
	_send_now(action)
	return ""


## The table has shown the last update: the next one, or else my time starts.
func resume() -> void:
	_table_waiting = true
	if _queue.is_empty():
		_send_now({"type": "ready"})
	else:
		_deliver.call_deferred()


func turn_seconds_left() -> float:
	if _turn_end == 0:
		return _turn_left
	return maxf(0.0, (_turn_end - Time.get_ticks_msec()) / 1000.0)


func look_seconds() -> float:
	return Kit.seconds("peek_look")


# --- Connection ---


func _open(path: String, first: Dictionary) -> void:
	var addresses: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ADDRESS_FILE))
	var address: String = addresses["public"] if not str(addresses["public"]).is_empty() \
			else addresses["test"]
	_first = first
	_socket = WebSocketPeer.new()
	if _socket.connect_to_url("%s/ws/%s" % [address, path]) != OK:
		_socket = null
		notice.emit(Kit.text("error_offline"))


func _process(delta: float) -> void:
	if _retry >= 0.0:
		_retry -= delta
		if _retry < 0.0:
			_open(code, {"type": "rejoin", "token": _token})
		return
	if _socket == null:
		return
	_socket.poll()
	match _socket.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _first.is_empty():
				_send_now(_first)
				_first = {}
			while _socket != null and _socket.get_available_packet_count() > 0:
				_receive(JSON.parse_string(_socket.get_packet().get_string_from_utf8()))
		WebSocketPeer.STATE_CLOSED:
			_socket = null
			if _token.is_empty():
				notice.emit(Kit.text("error_offline"))
			else:
				# A seat is waiting: keep trying.
				notice.emit(Kit.text("reconnecting"))
				_retry = RETRY_SECONDS


func _send_now(message: Dictionary) -> void:
	if _socket == null or _socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	message = message.duplicate()
	message["v"] = PROTOCOL
	_socket.send_text(JSON.stringify(message))


func _receive(data: Variant) -> void:
	if not data is Dictionary:
		return
	var message: Dictionary = _whole(data)
	match message.get("type", ""):
		"joined":
			code = message["code"]
			_token = message["token"]
			_remember()
		"lobby":
			_in_game = false
			seat = message["seat"]
			host = seat == 0
			players = message["players"]
			lobby_changed.emit()
		"view":
			_in_game = true
			host = message["host"]
			_finished = message["view"]["finished"]
			_queue.append(message)
			if _attached:
				_deliver()
			else:
				game_started.emit()
		"clock":
			_turn_left = message["turn_left"]
			_turn_end = Time.get_ticks_msec() + int(_turn_left * 1000.0) if _turn_left > 0 else 0
		"left":
			notice.emit(Kit.text("disconnected", {"player": message["name"]}))
		"error":
			# The seat is gone for good: stop asking for it.
			if message["code"] in ["no_room", "no_seat"]:
				_forget()
				_token = ""
			if not str(message["text"]).is_empty():
				notice.emit(message["text"])


## Hands the next update to the table, if it is ready for one.
func _deliver() -> void:
	if not _attached or not _table_waiting or _queue.is_empty():
		return
	_table_waiting = false
	var message: Dictionary = _queue.pop_front()
	var view: Dictionary = message["view"]
	_seats.clear()
	for entry: Dictionary in message["seats"]:
		_seats.append(entry.duplicate())
	_seats[view["me"]]["name"] = "Toi"
	_turn_left = message["turn_left"]
	_turn_end = 0
	updated.emit(view, message["events"])


## JSON gives only decimal numbers: the game counts with whole ones.
func _whole(value: Variant) -> Variant:
	if value is float and value == floorf(value):
		return int(value)
	if value is Array:
		return value.map(_whole)
	if value is Dictionary:
		var made := {}
		for key: Variant in value:
			made[key] = _whole(value[key])
		return made
	return value


func _remember() -> void:
	var file := ConfigFile.new()
	file.set_value("game", "code", code)
	file.set_value("game", "token", _token)
	file.save(SAVE)


func _forget() -> void:
	DirAccess.remove_absolute(SAVE)


func _reset() -> void:
	if _socket != null:
		_socket.close()
		# Sends what is left, such as "leave", before the socket is dropped.
		_socket.poll()
	_socket = null
	_first = {}
	_queue.clear()
	players = []
	code = ""
	_token = ""
	_in_game = false
	_finished = false
	_retry = -1.0
