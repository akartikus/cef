extends RefCounted
## Card data read from data/cards.json.

const PATH := "res://data/cards.json"

var families: Array[String] = []
## Family id -> French name.
var family_names: Dictionary = {}
## Family id -> French question.
var family_questions: Dictionary = {}
## Card id -> card entry of the JSON file.
var cards: Dictionary = {}
## Action cards each player draws on top of the starting ones.
var drawn_per_player := 0


func _init() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	for family: Dictionary in data["families"]:
		families.append(family["id"])
		family_names[family["id"]] = family["name"]
		family_questions[family["id"]] = family["question"]
	for card: Dictionary in data["cards"]:
		cards[card["id"]] = card
	drawn_per_player = int(data["drawn_per_player"])


## One id per physical sock.
func sock_deck() -> Array[String]:
	var deck: Array[String] = []
	for id: String in cards:
		if cards[id]["type"] == "sock":
			for i in int(cards[id]["copies"]):
				deck.append(id)
	return deck


func action_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in cards:
		if cards[id]["type"] == "action":
			ids.append(id)
	return ids


func answer(sock: String, family: String) -> bool:
	return family in cards[sock]["families"]


func is_pair(a: String, b: String) -> bool:
	for family: String in cards[a]["families"]:
		if answer(b, family):
			return true
	return false
