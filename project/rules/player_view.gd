extends RefCounted
## What one player is allowed to see. Build it field by field: never copy the state.
## Every sock on the table is face down for everybody: a view never names one.
## A sock is only named by an event, when its owner shows it.

const Game := preload("res://rules/game.gd")

const HIDDEN := "hidden"


static func build(game: Game, me: int) -> Dictionary:
	var players: Array = []
	for i in game.players.size():
		var source: Dictionary = game.players[i]
		var slots: Array = []
		for slot: Variant in source["slots"]:
			if slot == null:
				slots.append(null)
			else:
				slots.append({"card": HIDDEN,
						"markers": slot["markers"].duplicate(true)})
		var total := 0
		for count: int in source["hand"].values():
			total += count
		var player := {
			"slots": slots,
			"laid": source["laid"].duplicate(),
			"pairs": source["pairs"].duplicate(true),
			"used": source["used"].duplicate(),
			"action_count": total,
			"errors": source["errors"],
			"skips": source["skips"],
		}
		if i == me:
			player["hand"] = source["hand"].duplicate()
		players.append(player)
	return {
		"me": me,
		"current": game.current,
		"players": players,
		"theft": game.theft.duplicate(),
		"peek": {} if game.peek_slot < 0 else {"player": game.current, "slot": game.peek_slot},
		"finished": game.finished,
		"blocked": game.blocked,
		"winners": game.winners.duplicate(),
	}


## Events of a result that this player may receive.
static func events_for(events: Array, me: int) -> Array:
	var mine: Array = []
	for event: Dictionary in events:
		if event["to"] == Game.EVERYONE or event["to"] == me:
			mine.append(event["data"].duplicate(true))
	return mine
