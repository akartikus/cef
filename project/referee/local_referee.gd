extends Node
## Local referee against robots. It owns the full game state: the table only gets
## the filtered view and events of the human player, and sends intentions.
## The online referee will offer the same signal and functions.

const Game := preload("res://rules/game.gd")
const PlayerView := preload("res://rules/player_view.gd")
const Robot := preload("res://rules/robot.gd")
const Settings := preload("res://scenes/components/settings.gd")

## Sent after every change. The table calls resume() once it has shown it.
signal updated(view: Dictionary, events: Array)

const HUMAN := 0
## The first names and avatars are those of the mockups.
const SEATS: Array[Dictionary] = [
	{"name": "Toi", "avatar": "night"},
	{"name": "Léa", "avatar": "snack"},
	{"name": "Hugo", "avatar": "sport"},
	{"name": "Zoé", "avatar": "flowers"},
	{"name": "Max", "avatar": "stripes"},
	{"name": "Nina", "avatar": "double-knot"},
]
## A robot waits this long, with or without an Antitheft card.
const ROBOT_DELAY_MIN := 0.8
const ROBOT_DELAY_MAX := 1.5

## Tests set this above 1 to play faster.
var speed := 1.0
## Alone, the game can wait while the help or a question is open.
var pausable := true

var _game: Game
var _count := 3
var _robots: Array = []
var _rng := RandomNumberGenerator.new()
var _timer := Timer.new()
var _on_timeout: Callable
## Time the human player has left for this turn, and whether the timer is counting it.
var _turn_left := 0.0
var _timing_turn := false


func _ready() -> void:
	_timer.one_shot = true
	_timer.timeout.connect(func() -> void: _on_timeout.call())
	add_child(_timer)


func seats() -> Array[Dictionary]:
	return SEATS.slice(0, _count)


## Seconds the human player has left to play this turn.
func turn_seconds_left() -> float:
	if _timing_turn and not _timer.is_stopped():
		return _timer.time_left * speed
	return _turn_left


## Seconds a sock stays open for a peek: solo play leaves one more than online.
func look_seconds() -> float:
	return _style_duration("peek_look_solo") / 1000.0


func start(seed_value: int = -1) -> void:
	_stop_timer()
	if seed_value < 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value
	_count = Settings.read("players")
	_game = Game.new(_count, _rng.randi())
	var levels: Dictionary = JSON.parse_string(
			FileAccess.get_file_as_string("res://data/robots.json"))
	_robots = [null]
	for i in range(1, _count):
		_robots.append(Robot.new(_rng.randi(), levels[Settings.read("level")]))
	_broadcast([])


## Sends an intention of the human player. Returns an error code, or "".
func send(action: Dictionary) -> String:
	var result := _game.apply(HUMAN, action)
	if result["ok"]:
		_stop_timer()
		_broadcast(result["events"])
	return result["error"]


## The table is ready for the next move.
func resume() -> void:
	if _game.finished:
		return
	var actor: int = _game.current if _game.theft.is_empty() else _game.theft["target"]
	if actor != HUMAN:
		_wait(_rng.randf_range(ROBOT_DELAY_MIN, ROBOT_DELAY_MAX), _play_robot.bind(actor))
	elif not _game.theft.is_empty():
		# No answer in time: let it happen.
		var limit: int = _style_duration("antitheft_reaction")
		_wait(limit / 1000.0, func() -> void: send({"type": "answer_steal", "choice": "allow"}))
	else:
		_wait(_turn_left, _expire_turn)
		_timing_turn = true


func _expire_turn() -> void:
	_timing_turn = false
	var result := _game.expire_turn()
	if result["ok"]:
		_broadcast(result["events"])


## Keeps what is left of the turn: looking at a sock does not give a new one.
func _stop_timer() -> void:
	_turn_left = turn_seconds_left()
	_timing_turn = false
	_timer.stop()


func _wait(seconds: float, then: Callable) -> void:
	_on_timeout = then
	_timing_turn = false
	_timer.start(seconds / speed)


func _play_robot(actor: int) -> void:
	var action: Dictionary = _robots[actor].choose(PlayerView.build(_game, actor))
	var result := _game.apply(actor, action)
	if result["ok"]:
		_broadcast(result["events"])
	else:
		push_error("Robot action refused: " + result["error"])


func _broadcast(events: Array) -> void:
	# A new game or a new turn starts with the full time.
	if events.is_empty() or events.any(func(event: Dictionary) -> bool:
			return event["data"]["kind"] == "turn"):
		_turn_left = _style_duration("turn") / 1000.0
	for i in range(1, _count):
		_robots[i].observe(PlayerView.build(_game, i), PlayerView.events_for(events, i))
	updated.emit(PlayerView.build(_game, HUMAN), PlayerView.events_for(events, HUMAN))


func _style_duration(key: String) -> int:
	var style: Dictionary = JSON.parse_string(
			FileAccess.get_file_as_string("res://data/style.json"))
	return int(style["durations_ms"][key])
