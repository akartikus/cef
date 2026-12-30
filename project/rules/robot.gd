extends RefCounted
## Thinking robot (part 11 of the rules document). It only uses what a player may see:
## its filtered views, its filtered events, and what it remembers from them.

const Cards := preload("res://rules/cards.gd")

var catalog := Cards.new()
var rng := RandomNumberGenerator.new()
## Chance of success needed to propose a pair or to steal. A lower value is an easier robot.
var threshold := 0.7
## Chance to forget each remembered sock, every time something happens.
var forget := 0.0
var block_chance := 0.5
## Vector2i(player, slot) -> card id the robot was shown and still remembers.
var known: Dictionary = {}
## Own slot pairs that were proposed and refused: Vector2i(lower, higher).
var failed: Array[Vector2i] = []
var _me := 0


## level is one entry of data/robots.json.
func _init(seed_value: int, level: Dictionary) -> void:
	rng.seed = seed_value
	threshold = level["threshold"]
	forget = level["forget"]
	block_chance = level["block_chance"]


## Call after every update, with the view and the events of this robot.
func observe(view: Dictionary, events: Array) -> void:
	_me = view["me"]
	if not events.is_empty() and forget > 0.0:
		for place: Vector2i in known.keys():
			if rng.randf() < forget:
				known.erase(place)
	for event: Dictionary in events:
		match event["kind"]:
			"cards_shown":
				for i in event["slots"].size():
					known[Vector2i(event["player"], event["slots"][i])] = event["cards"][i]
			"card_seen":
				known[Vector2i(_me, event["slot"])] = event["card"]
			"pair_success":
				for slot: int in [event["slot"], event["other_slot"]]:
					known.erase(Vector2i(event["player"], slot))
					if event["player"] == _me:
						_forget_failures(slot)
			"pair_fail":
				if event["player"] == _me:
					failed.append(_slot_pair(event["slot"], event["other_slot"]))
			"steal_done":
				_follow_swap(Vector2i(event["thief"], event["thief_slot"]),
						Vector2i(event["target"], event["target_slot"]))


## Nobody looks during a steal, but the memory of each sock moves with it.
func _follow_swap(a: Vector2i, b: Vector2i) -> void:
	var card_a: Variant = known.get(a)
	var card_b: Variant = known.get(b)
	known.erase(a)
	known.erase(b)
	if card_a != null:
		known[b] = card_a
	if card_b != null:
		known[a] = card_b
	for place: Vector2i in [a, b]:
		if place.x == _me:
			_forget_failures(place.y)


func _slot_pair(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a, b), maxi(a, b))


## The sock in this slot changed or left.
func _forget_failures(slot: int) -> void:
	failed.assign(failed.filter(func(pair: Vector2i) -> bool: return pair.x != slot and pair.y != slot))


## Returns an action, or {} if this robot has nothing to do.
func choose(view: Dictionary) -> Dictionary:
	if view["finished"]:
		return {}
	var me: int = view["me"]
	var mine: Dictionary = view["players"][me]
	var theft: Dictionary = view["theft"]
	if not theft.is_empty():
		if theft["target"] != me:
			return {}
		var block: bool = mine["hand"]["double-knot"] > 0 \
				and (known.has(Vector2i(me, theft["target_slot"])) or rng.randf() < block_chance)
		return {"type": "answer_steal", "choice": "double_knot" if block else "allow"}
	if view["current"] != me:
		return {}
	if not view["peek"].is_empty():
		return {"type": "mark", "family": _useful_mark(view, view["peek"]["slot"])}

	var chances := candidates(view)
	var slots: Array = chances.keys()
	var pair := _best_pair(chances, slots)
	if pair["chance"] >= threshold:
		return {"type": "propose_pair", "slot": pair["a"], "other_slot": pair["b"]}

	if mine["hand"]["steal"] > 0:
		var theft_choice := _best_theft(view, chances)
		if theft_choice["chance"] >= threshold:
			return theft_choice["action"]

	if mine["hand"]["draught"] > 0:
		var unsure := _most_uncertain(chances)
		if unsure >= 0:
			return {"type": "peek", "slot": unsure}

	var question := _best_question(chances)
	if not question.is_empty():
		return question

	# Nothing left to learn: take the remaining chance so the game cannot loop.
	if pair["chance"] > 0.0:
		return {"type": "propose_pair", "slot": pair["a"], "other_slot": pair["b"]}
	if mine["hand"]["steal"] > 0:
		var target: int = (me + rng.randi_range(1, view["players"].size() - 1)) \
				% view["players"].size()
		return {"type": "steal", "slot": _pick(slots), "target": target,
				"target_slot": _pick(_filled(view["players"][target]))}
	return {"type": "ask", "slot": _pick(slots), "family": catalog.families[0]}


## Own slot -> {card id: probability}.
func candidates(view: Dictionary) -> Dictionary:
	var me: int = view["me"]
	var left := _unseen(view)
	var result: Dictionary = {}
	for slot: int in _filled(view["players"][me]):
		result[slot] = _odds(view, me, slot, left)
	_apply_failures(result)
	return result


## Card id -> how many are neither laid in a pair nor remembered at a place.
func _unseen(view: Dictionary) -> Dictionary:
	var left: Dictionary = {}
	for card in catalog.sock_deck():
		left[card] = left.get(card, 0) + 1
	for player: Dictionary in view["players"]:
		for placed: Array in player["pairs"]:
			for card: String in placed:
				left[card] -= 1
	for card: String in known.values():
		left[card] -= 1
	return left


## What the sock at this place may be, from memory or from its markers.
func _odds(view: Dictionary, player: int, slot: int, left: Dictionary) -> Dictionary:
	var place := Vector2i(player, slot)
	if known.has(place):
		return {known[place]: 1.0}
	var markers: Array = view["players"][player]["slots"][slot]["markers"]
	var odds: Dictionary = {}
	var total := 0.0
	for card: String in left:
		if left[card] > 0 and _matches(card, markers):
			odds[card] = float(left[card])
			total += left[card]
	for card: String in odds:
		odds[card] /= total
	return odds


## If one sock of a refused pair is known, the other cannot pair with it.
func _apply_failures(result: Dictionary) -> void:
	for pair in failed:
		for ends: Array in [[pair.x, pair.y], [pair.y, pair.x]]:
			var first := Vector2i(_me, ends[0])
			if not known.has(first) or known.has(Vector2i(_me, ends[1])) or not result.has(ends[1]):
				continue
			var odds: Dictionary = result[ends[1]]
			var total := 0.0
			for card: String in odds.keys():
				if catalog.is_pair(known[first], card):
					odds.erase(card)
				else:
					total += odds[card]
			for card: String in odds:
				odds[card] /= total


func _matches(card: String, markers: Array) -> bool:
	for marker: Dictionary in markers:
		if catalog.answer(card, marker["family"]) != marker["yes"]:
			return false
	return true


func _pair_chance(a: Dictionary, b: Dictionary) -> float:
	var chance := 0.0
	for first: String in a:
		for second: String in b:
			if catalog.is_pair(first, second):
				chance += a[first] * b[second]
	return chance


func _best_pair(chances: Dictionary, slots: Array) -> Dictionary:
	var best := {"a": -1, "b": -1, "chance": 0.0}
	for i in slots.size():
		for j in range(i + 1, slots.size()):
			if _slot_pair(slots[i], slots[j]) in failed:
				continue
			var chance := _pair_chance(chances[slots[i]], chances[slots[j]])
			if chance > best["chance"]:
				best = {"a": slots[i], "b": slots[j], "chance": chance}
	return best


## Give one sock, take one that is likely to pair with another of mine.
func _best_theft(view: Dictionary, chances: Dictionary) -> Dictionary:
	var best := {"chance": 0.0}
	var left := _unseen(view)
	# Own slot -> {card: chance that this card pairs with it}. Computed once, used for every target.
	var partner: Dictionary = {}
	for kept: int in chances:
		var odds: Dictionary = {}
		for card: String in left:
			odds[card] = _pair_chance({card: 1.0}, chances[kept])
		partner[kept] = odds
	for target in view["players"].size():
		if target == view["me"]:
			continue
		for target_slot: int in _filled(view["players"][target]):
			var taken := _odds(view, target, target_slot, left)
			for kept: int in chances:
				var chance := 0.0
				for card: String in taken:
					chance += taken[card] * partner[kept][card]
				if chance <= best["chance"]:
					continue
				for given: int in chances:
					if given != kept:
						best = {"chance": chance, "action": {"type": "steal", "slot": given,
								"target": target, "target_slot": target_slot}}
						break
	return best


## The slot with the most possible cards, or -1 if every slot is certain.
func _most_uncertain(chances: Dictionary) -> int:
	var found := -1
	var most := 1
	for slot: int in chances:
		if chances[slot].size() > most:
			most = chances[slot].size()
			found = slot
	return found


## The question whose answer is closest to a coin flip.
func _best_question(chances: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_gain := 0.0
	for slot: int in chances:
		for family in catalog.families:
			var yes := 0.0
			for card: String in chances[slot]:
				if catalog.answer(card, family):
					yes += chances[slot][card]
			var gain := minf(yes, 1.0 - yes)
			if gain > best_gain + 0.0001:
				best_gain = gain
				best = {"type": "ask", "slot": slot, "family": family}
	return best


## After a peek, mark a family the sock has, or stay silent.
func _useful_mark(view: Dictionary, slot: int) -> String:
	var place := Vector2i(view["me"], slot)
	if not known.has(place):
		return ""
	var marked: Array = []
	for marker: Dictionary in view["players"][view["me"]]["slots"][slot]["markers"]:
		marked.append(marker["family"])
	for family in catalog.families:
		if catalog.answer(known[place], family) and family not in marked:
			return family
	return ""


func _filled(player: Dictionary) -> Array[int]:
	var found: Array[int] = []
	for i in player["slots"].size():
		if player["slots"][i] != null:
			found.append(i)
	return found


func _pick(list: Array) -> int:
	return list[rng.randi_range(0, list.size() - 1)]
