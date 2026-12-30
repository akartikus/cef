extends "res://referee/local_referee.gd"
## A guided game against one scripted opponent, on the real table. The deal and every
## move are written in advance: only the move asked for is accepted. No time limit.

const Kit := preload("res://scenes/components/kit.gd")

const GUIDED := true
const OPPONENT := 1
const PAUSE_SECONDS := 1.2
## Socks of each line, the player first. They make every step of SCRIPT come true.
const DEAL := [
	["stripes", "stripes", "night", "snack", "holes", "sport"],
	["night", "sport", "flowers", "snack", "sport", "flowers"],
]
## Every move in order. "hint" is the key of the text that asks the player for it.
const SCRIPT := [
	{"by": HUMAN, "hint": "tutorial_ask",
			"action": {"type": "ask", "slot": 0, "family": "stripes"}},
	{"by": OPPONENT, "action": {"type": "ask", "slot": 0, "family": "night"}},
	{"by": HUMAN, "hint": "tutorial_ask_again",
			"action": {"type": "ask", "slot": 1, "family": "stripes"}},
	{"by": OPPONENT, "action": {"type": "ask", "slot": 1, "family": "flowers"}},
	{"by": HUMAN, "hint": "tutorial_pair",
			"action": {"type": "propose_pair", "slot": 0, "other_slot": 1}},
	{"by": OPPONENT,
			"action": {"type": "steal", "slot": 3, "target": HUMAN, "target_slot": 5}},
	{"by": HUMAN, "hint": "tutorial_block",
			"action": {"type": "answer_steal", "choice": "double_knot"}},
	{"by": HUMAN, "hint": "tutorial_peek", "action": {"type": "peek", "slot": 2}},
	{"by": HUMAN, "hint": "tutorial_mark", "action": {"type": "mark", "family": "night"}},
	{"by": OPPONENT, "action": {"type": "ask", "slot": 2, "family": "flowers"}},
	{"by": HUMAN, "hint": "tutorial_steal",
			"action": {"type": "steal", "slot": 4, "target": OPPONENT, "target_slot": 0}},
	{"by": OPPONENT, "action": {"type": "answer_steal", "choice": "allow"}},
	{"by": OPPONENT, "action": {"type": "ask", "slot": 3, "family": "snack"}},
	{"by": HUMAN, "hint": "tutorial_win",
			"action": {"type": "propose_pair", "slot": 2, "other_slot": 4}},
]

var _step := 0


## What to tell the player now, or "".
func hint() -> String:
	if _step >= SCRIPT.size() or SCRIPT[_step]["by"] != HUMAN:
		return ""
	return Kit.text(SCRIPT[_step]["hint"])


## The move the player is asked for, or {}.
func asked() -> Dictionary:
	if _step >= SCRIPT.size() or SCRIPT[_step]["by"] != HUMAN:
		return {}
	return SCRIPT[_step]["action"]


func start(_seed_value: int = -1) -> void:
	_timer.stop()
	_step = 0
	_count = DEAL.size()
	_game = Game.new(_count, 1)
	for player in _count:
		for slot in DEAL[player].size():
			_game.players[player]["slots"][slot] = {"card": DEAL[player][slot], "markers": []}
	_game.current = HUMAN
	_broadcast([])


func send(action: Dictionary) -> String:
	if _step >= SCRIPT.size() or SCRIPT[_step]["by"] != HUMAN \
			or not _is_asked(action, SCRIPT[_step]["action"]):
		return "tutorial_wrong"
	return _apply(HUMAN, action)


func resume() -> void:
	if not _game.finished and _step < SCRIPT.size() and SCRIPT[_step]["by"] == OPPONENT:
		_wait(PAUSE_SECONDS, func() -> void:
			var error := _apply(OPPONENT, SCRIPT[_step]["action"].duplicate())
			if not error.is_empty():
				push_error("Tutorial move refused: " + error))


func turn_seconds_left() -> float:
	return 0.0


func _apply(player: int, action: Dictionary) -> String:
	var result := _game.apply(player, action)
	if result["ok"]:
		# Before the table hears of it: it asks for the next hint while showing.
		_step += 1
		_broadcast(result["events"])
	return result["error"]


## The two socks of a pair may be touched in either order.
func _is_asked(action: Dictionary, asked: Dictionary) -> bool:
	if asked["type"] == "propose_pair" and action.get("type") == "propose_pair":
		return [action["slot"], action["other_slot"]].all(func(slot: int) -> bool:
			return slot == asked["slot"] or slot == asked["other_slot"])
	return action == asked


func _broadcast(events: Array) -> void:
	updated.emit(PlayerView.build(_game, HUMAN), PlayerView.events_for(events, HUMAN))
