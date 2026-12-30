extends RefCounted
## Full game state and rules. Never give this object to a screen or a robot.

const Cards := preload("res://rules/cards.gd")
const Reglages := preload("res://rules/rule_values.gd")

const STEAL := "steal"
const DOUBLE_KNOT := "double-knot"
const DRAUGHT := "draught"
## Value of "to" for an event that every player receives.
const EVERYONE := -1

var catalog := Cards.new()
## Each player: slots, laid, pairs, hand, used, errors, skips.
## laid has one entry per slot: null, or the card of a winning pair lying face up there.
## A slot is null (empty) or {"card": String, "markers": Array}.
var players: Array[Dictionary] = []
var discarded_socks: Array[String] = []
var discarded_actions: Array[String] = []
var current := 0
## Theft waiting for the target's answer: thief, thief_slot, target, target_slot.
var theft: Dictionary = {}
## Slot the current player is looking at, or -1.
var peek_slot := -1
var finished := false
var blocked := false
var winners: Array[int] = []

var _rng := RandomNumberGenerator.new()


func _init(player_count: int, seed_value: int) -> void:
	assert(player_count >= Reglages.MIN_PLAYERS and player_count <= Reglages.MAX_PLAYERS)
	_rng.seed = seed_value
	_deal(player_count)
	current = _rng.randi_range(0, player_count - 1)


## Applies one action. An invalid action changes nothing.
## Returns {"ok": bool, "error": String, "events": Array of {"to": int, "data": Dictionary}}.
func apply(player: int, action: Dictionary) -> Dictionary:
	var events: Array[Dictionary] = []
	var error := _dispatch(player, action, events)
	return {"ok": error.is_empty(), "error": error, "events": events}


func _dispatch(player: int, action: Dictionary, events: Array[Dictionary]) -> String:
	if finished:
		return "game_over"
	if player < 0 or player >= players.size():
		return "unknown_player"
	var type := str(action.get("type", ""))
	if not theft.is_empty():
		if type != "answer_steal" or player != theft["target"]:
			return "waiting_for_theft_answer"
		return _answer_theft(str(action.get("choice", "")), events)
	if player != current:
		return "not_your_turn"
	if peek_slot >= 0:
		if type != "mark":
			return "waiting_for_mark"
		return _mark(str(action.get("family", "")), events)
	match type:
		"ask":
			return _ask(_index(action, "slot"), str(action.get("family", "")), events)
		"propose_pair":
			return _propose_pair(_index(action, "slot"), _index(action, "other_slot"), events)
		"steal":
			return _steal(_index(action, "slot"), _index(action, "target"),
					_index(action, "target_slot"), events)
		"peek":
			return _peek(_index(action, "slot"), events)
	return "unknown_action"


## The current player ran out of time: the turn is passed. A peek stays unmarked.
## A theft has its own shorter limit, so nothing happens while one is waiting.
func expire_turn() -> Dictionary:
	var events: Array[Dictionary] = []
	if finished or not theft.is_empty():
		return {"ok": false, "error": "no_turn_to_expire", "events": events}
	peek_slot = -1
	_emit(events, {"kind": "time_up", "player": current})
	_end_turn(events)
	return {"ok": true, "error": "", "events": events}


## Reads a whole number. JSON gives floats, so 2.0 is accepted.
func _index(action: Dictionary, key: String) -> int:
	var value: Variant = action.get(key)
	if value is int:
		return value
	if value is float and value == floorf(value):
		return int(value)
	return -1


func _has_sock(player: int, slot: int) -> bool:
	if slot < 0 or slot >= Reglages.SOCKS_PER_PLAYER:
		return false
	return players[player]["slots"][slot] != null


func _ask(slot: int, family: String, events: Array[Dictionary]) -> String:
	if not _has_sock(current, slot):
		return "empty_slot"
	if family not in catalog.families:
		return "unknown_family"
	_show_to_others([slot], family, events)
	_add_marker("answer", slot, family, events)
	_end_turn(events)
	return ""


## The current player shows socks without seeing them. family is "" for a pair.
func _show_to_others(slots: Array, family: String, events: Array[Dictionary]) -> void:
	var shown: Array = []
	for slot: int in slots:
		shown.append(players[current]["slots"][slot]["card"])
	for other in players.size():
		if other != current:
			_emit(events, {"kind": "cards_shown", "player": current, "slots": slots.duplicate(),
					"cards": shown.duplicate(), "family": family}, other)


func _add_marker(kind: String, slot: int, family: String, events: Array[Dictionary]) -> void:
	var sock: Dictionary = players[current]["slots"][slot]
	var yes := catalog.answer(sock["card"], family)
	sock["markers"].append({"family": family, "yes": yes})
	_emit(events, {"kind": kind, "player": current, "slot": slot, "family": family, "yes": yes})


func _propose_pair(slot: int, other: int, events: Array[Dictionary]) -> String:
	if slot == other or not _has_sock(current, slot) or not _has_sock(current, other):
		return "empty_slot"
	var player := players[current]
	var a: String = player["slots"][slot]["card"]
	var b: String = player["slots"][other]["card"]
	_show_to_others([slot, other], "", events)
	if catalog.is_pair(a, b):
		player["pairs"].append([a, b])
		player["laid"][slot] = a
		player["laid"][other] = b
		player["slots"][slot] = null
		player["slots"][other] = null
		_emit(events, {"kind": "pair_success", "player": current,
				"slot": slot, "other_slot": other, "cards": [a, b]})
		if player["pairs"].size() >= Reglages.PAIRS_TO_WIN:
			_finish([current], events)
			return ""
	else:
		player["errors"] += 1
		var step := mini(player["errors"], Reglages.PENALTIES.size()) - 1
		player["skips"] = Reglages.PENALTIES[step]
		_emit(events, {"kind": "pair_fail", "player": current,
				"slot": slot, "other_slot": other, "skips": player["skips"]})
	_end_turn(events)
	return ""


func _steal(slot: int, target: int, target_slot: int, events: Array[Dictionary]) -> String:
	if players[current]["hand"][STEAL] <= 0:
		return "no_card"
	if target < 0 or target >= players.size() or target == current:
		return "bad_target"
	if not _has_sock(current, slot) or not _has_sock(target, target_slot):
		return "empty_slot"
	_spend(current, STEAL)
	theft = {"thief": current, "thief_slot": slot, "target": target, "target_slot": target_slot}
	var public := theft.duplicate()
	public["kind"] = "steal_announced"
	_emit(events, public)
	# Only the target learns whether it can block. Everyone else always waits.
	_emit(events, {"kind": "steal_received",
			"can_block": players[target]["hand"][DOUBLE_KNOT] > 0}, target)
	return ""


func _answer_theft(choice: String, events: Array[Dictionary]) -> String:
	var target: int = theft["target"]
	if choice == "double_knot":
		if players[target]["hand"][DOUBLE_KNOT] <= 0:
			return "no_card"
		_spend(target, DOUBLE_KNOT)
		_emit(events, {"kind": "steal_cancelled", "thief": theft["thief"], "target": target})
	elif choice == "allow":
		var thief_slots: Array = players[theft["thief"]]["slots"]
		var target_slots: Array = players[target]["slots"]
		var given: Dictionary = thief_slots[theft["thief_slot"]]
		# The whole slot moves, so markers follow their sock.
		thief_slots[theft["thief_slot"]] = target_slots[theft["target_slot"]]
		target_slots[theft["target_slot"]] = given
		var public := theft.duplicate()
		public["kind"] = "steal_done"
		_emit(events, public)
	else:
		return "bad_choice"
	theft = {}
	_end_turn(events)
	return ""


func _peek(slot: int, events: Array[Dictionary]) -> String:
	if players[current]["hand"][DRAUGHT] <= 0:
		return "no_card"
	if not _has_sock(current, slot):
		return "empty_slot"
	_spend(current, DRAUGHT)
	peek_slot = slot
	_emit(events, {"kind": "peek", "player": current, "slot": slot})
	_emit(events, {"kind": "card_seen", "slot": slot,
			"card": players[current]["slots"][slot]["card"]}, current)
	return ""


## An empty family means "say nothing".
func _mark(family: String, events: Array[Dictionary]) -> String:
	if not family.is_empty():
		if family not in catalog.families:
			return "unknown_family"
		_add_marker("marker", peek_slot, family, events)
	peek_slot = -1
	_end_turn(events)
	return ""


func _spend(player: int, card: String) -> void:
	players[player]["hand"][card] -= 1
	players[player]["used"].append(card)


func _end_turn(events: Array[Dictionary]) -> void:
	if _is_blocked():
		blocked = true
		var best := 0
		for player in players:
			best = maxi(best, player["pairs"].size())
		var leaders: Array[int] = []
		for i in players.size():
			if players[i]["pairs"].size() == best:
				leaders.append(i)
		_finish(leaders, events)
		return
	while true:
		current = (current + 1) % players.size()
		if players[current]["skips"] == 0:
			break
		players[current]["skips"] -= 1
		_emit(events, {"kind": "turn_skipped", "player": current,
				"skips": players[current]["skips"]})
	_emit(events, {"kind": "turn", "player": current})


## Blocked: no Steal left in any hand, and no possible pair in any line.
func _is_blocked() -> bool:
	for player in players:
		if player["hand"][STEAL] > 0:
			return false
		var socks: Array[String] = []
		for slot: Variant in player["slots"]:
			if slot != null:
				socks.append(slot["card"])
		for i in socks.size():
			for j in range(i + 1, socks.size()):
				if catalog.is_pair(socks[i], socks[j]):
					return false
	return true


func _finish(who: Array[int], events: Array[Dictionary]) -> void:
	finished = true
	winners = who
	_emit(events, {"kind": "end", "winners": who.duplicate(), "blocked": blocked})


func _emit(events: Array[Dictionary], data: Dictionary, to: int = EVERYONE) -> void:
	events.append({"to": to, "data": data})


func _deal(player_count: int) -> void:
	var socks := catalog.sock_deck()
	_shuffle(socks)
	for i in player_count:
		var slots: Array = []
		for s in Reglages.SOCKS_PER_PLAYER:
			slots.append({"card": socks.pop_back(), "markers": []})
		var hand := {}
		for id in catalog.action_ids():
			hand[id] = int(catalog.cards[id]["starting_hand"])
		var laid: Array = []
		laid.resize(Reglages.SOCKS_PER_PLAYER)
		players.append({"slots": slots, "laid": laid, "pairs": [], "hand": hand, "used": [],
				"errors": 0, "skips": 0})
	discarded_socks = socks

	var draw: Array[String] = []
	for id in catalog.action_ids():
		var card: Dictionary = catalog.cards[id]
		for i in int(card["in_draw"]):
			draw.append(id)
		var left := int(card["copies"]) - int(card["in_draw"]) \
				- int(card["starting_hand"]) * player_count
		for i in left:
			discarded_actions.append(id)
	_shuffle(draw)
	for player in players:
		for i in catalog.drawn_per_player:
			player["hand"][draw.pop_back()] += 1
	discarded_actions.append_array(draw)


## Fisher-Yates with our own generator, so a seed replays the same game.
func _shuffle(list: Array[String]) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var kept := list[i]
		list[i] = list[j]
		list[j] = kept
