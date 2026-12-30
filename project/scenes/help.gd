extends Control
## The help of the table: the two reminder cards of the real game, and the cards.
## It keeps running while the game is paused under it.

const Kit := preload("res://scenes/components/kit.gd")
const Card := preload("res://scenes/components/card.gd")
const Cards := preload("res://rules/cards.gd")

const PAGES := ["pairs", "turn", "cards"]
const ACTIONS := ["steal", "double-knot", "draught"]
## One double-sided sock stands for all of them.
const SOCKS := ["stripes", "flowers", "night", "snack", "sport", "wildcard", "holes",
		"double-stripes-flowers"]

signal closed

var catalog: Cards
## Height the screen has beyond the design.
var extra := 0.0
var _page := "pairs"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 10
	_draw_page()


func _draw_page() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var shade := ColorRect.new()
	shade.color = Kit.color("bg_cream")
	# Wider than the screen, whatever its margins are.
	shade.position = Vector2(-500, -500)
	shade.size = Vector2(1400, 2000)
	add_child(shade)
	Kit.button(self, "round-close", Rect2(336, 8, 44, 47), "Fermer", closed.emit)
	if _page == "cards":
		_draw_cards()
	else:
		_draw_text_page()
	for i in PAGES.size():
		var id: String = PAGES[i]
		Kit.soft_button(self, "help_" + id, Rect2(12 + i * 124, 766 + extra, 118, 64),
				Kit.text("help_" + id), "", _show_page.bind(id), true,
				Kit.color("primary") if id == _page else Color.WHITE)


func _show_page(id: String) -> void:
	_page = id
	_draw_page()


## "Les paires" and "Ton tour": one flat panel per case, as on the rules screen.
func _draw_text_page() -> void:
	var top := 70.0 + extra / 2.0
	Kit.label(self, Kit.text("help_" + _page), Rect2(60, 8, 270, 47), 28)
	if _page == "pairs":
		for i in catalog.families.size():
			Kit.image(self, "markers/%s-yes.png" % catalog.families[i],
					Rect2(55 + i * 58, top, 48, 48))
	else:
		Kit.label(self, Kit.text("help_turn_intro"), Rect2(20, top + 8, 350, 32), 20)
	var parts: Array = Kit.texts["help_pages"][_page]
	for i in parts.size():
		var y := top + 66.0 + i * 118.0
		Kit.panel(self, Rect2(12, y, 366, 108), Kit.color("seat"))
		Kit.label(self, parts[i]["title"], Rect2(28, y + 8, 334, 34), 24,
				HORIZONTAL_ALIGNMENT_LEFT)
		var body := Kit.label(self, parts[i]["text"], Rect2(28, y + 46, 334, 56), 20,
				HORIZONTAL_ALIGNMENT_LEFT)
		body.vertical_alignment = VERTICAL_ALIGNMENT_TOP


func _draw_cards() -> void:
	var top := 62.0 + extra / 2.0
	for i in ACTIONS.size():
		var info: Dictionary = catalog.cards[ACTIONS[i]]
		var y := top + i * 100.0
		Kit.panel(self, Rect2(10, y, 370, 94), Kit.color("seat"))
		_picture(ACTIONS[i], Rect2(22, y + 6, 58, 82))
		Kit.label(self, info["name"], Rect2(96, y + 2, 272, 26), 20, HORIZONTAL_ALIGNMENT_LEFT)
		var effect := Kit.label(self, info["effect"], Rect2(96, y + 26, 280, 66), 16,
				HORIZONTAL_ALIGNMENT_LEFT)
		effect.add_theme_constant_override("line_spacing", -5)
	for i in SOCKS.size():
		var at := Vector2(16 + (i % 4) * 92, top + 312 + (i / 4) * 164)
		_picture(SOCKS[i], Rect2(at.x + 3, at.y, 76, 106))
		var name: String = Kit.text("help_double") if SOCKS[i].begins_with("double-") \
				else str(catalog.cards[SOCKS[i]]["name"])
		# One line: the longest name is a little wider than its card.
		var label := Kit.label(self, name, Rect2(at.x - 14, at.y + 110, 110, 24), 16)
		label.autowrap_mode = TextServer.AUTOWRAP_OFF


func _picture(id: String, rect: Rect2) -> void:
	var path: String = catalog.cards[id]["image"]
	Kit.image(self, path.trim_prefix("images/"), rect).material = Card.corners()
