extends Control
## The game table. It never sees the full state: it shows the view it receives and
## sends intentions to the referee. The screen is rebuilt after every change, then
## the event is animated. A tap speeds the animations up.

const Kit := preload("res://scenes/components/kit.gd")
const Anim := preload("res://scenes/components/anim.gd")
const Audio := preload("res://scenes/components/audio.gd")
const Settings := preload("res://scenes/components/settings.gd")
const Card := preload("res://scenes/components/card.gd")
const Cards := preload("res://rules/cards.gd")
const Referee := preload("res://referee/local_referee.gd")
const Sheet := preload("res://scenes/components/sheet.gd")
const TutorialSteps := preload("res://scenes/components/tutorial_steps.gd")
const Help := preload("res://scenes/help.gd")

## Width and smallest height of the layout, in points.
const DESIGN := Vector2(390, 844)
const PANEL_TOP := 62.0
const PANEL_HEIGHT := 124.0
const PANEL_GAP := 10.0
## Top of my own box, on the smallest screen.
const OWN_TOP := 576.0
const FAST := 4.0
## A timer turns red for its last seconds.
const LAST_SECONDS := 5.0
## The arrow of the tutorial: its size, and how much it leans.
const GUIDE_ARROW_SCALE := 0.23
const GUIDE_TILT := 0.3
const BACK := "cards/back-sock.webp"
const ACTION_ICONS := {"steal": "steal", "antitheft": "antitheft", "wink": "peek"}

## Sent with "home" to leave the table.
signal go(screen: String)

## The local referee, or the online one given before the table enters the tree.
var referee: Node
## Nodes of the last redraw, for the animations.
var _cards: Dictionary = {}
var _skip_badges: Dictionary = {}
var _large: Array[Control] = []
var _bubble_node: Control
var _lifted: Array[Vector2i] = []
var catalog := Cards.new()
## Tests set this to a fixed number to replay a game.
var seed_value := -1
var view: Dictionary = {}
## True while events are being shown: no input.
var busy := false

## "", "ask", "pair", "steal" or "peek".
var mode := ""
var own_slots: Array[int] = []
var target := -1
var target_slot := -1
var family := ""

var _message := ""
var _bubble := ""
## Cards to outline, as Vector2i(player, slot).
var _outlines: Array[Vector2i] = []
## Own sock shown during a peek. Forgotten right after.
var _peeked := ""
## A "cards_shown" event while its socks are on screen. Forgotten right after.
var _shown: Dictionary = {}
var _actor := -1
## The question or theft to make stand out: {"kind", "player", "cards"}, and for a
## theft "target". Empty otherwise.
var _spot: Dictionary = {}
var _turn_bar: TextureProgressBar
var _turn_label: Label
## The help button stays above everything. The help is null when closed.
var _help_button: TextureButton
var _help: Help
var _help_opened := 0
## While the quit question is open, the robots and the timers wait.
var _quit_asked := false:
	set(value):
		if value == _quit_asked:
			return
		_quit_asked = value
		# Online, the others play on.
		if referee.pausable:
			referee.process_mode = Node.PROCESS_MODE_DISABLED if value \
					else Node.PROCESS_MODE_INHERIT
		if value:
			_quit_opened = Time.get_ticks_msec()
		elif referee.pausable:
			_theft_end += Time.get_ticks_msec() - _quit_opened
var _quit_opened := 0
## Opponent whose line is shown large, or -1.
var _zoomed := -1
var _generation := 0
var _theft_end := 0
var _countdown: TextureProgressBar
var _content := Control.new()
## Height the screen has beyond DESIGN. The top stays up, the bottom stays down.
var _extra := 0.0


func _ready() -> void:
	theme = Kit.theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var background := TextureRect.new()
	background.texture = Kit.texture("backgrounds/paper-cream.png")
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_TILE
	background.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	background.scale = Vector2.ONE * 0.25
	add_child(background)
	_content.size = DESIGN
	add_child(_content)
	_help_button = Kit.button(self, "round-help", Rect2(0, 0, 44, 47), "Aide", _open_help)
	_help_button.z_index = 5
	resized.connect(_place.bind(background))
	_place(background)

	if referee == null:
		referee = Referee.new()
		add_child(referee)
	else:
		# The online referee lives in main; the tutorial one comes with this table.
		if referee.get_parent() == null:
			add_child(referee)
		if referee.has_signal("notice"):
			referee.notice.connect(_toast)
	referee.updated.connect(_on_updated)
	referee.start(seed_value)


func _place(background: Control) -> void:
	background.size = size * 4.0
	var area := Rect2(Vector2.ZERO, size)
	if OS.has_feature("mobile"):
		var screen := Vector2(DisplayServer.screen_get_size())
		var safe := Rect2(DisplayServer.get_display_safe_area())
		if screen.x > 0 and screen.y > 0 and safe.has_area():
			area = Rect2(safe.position * size / screen, safe.size * size / screen)
	_extra = maxf(-50.0, area.size.y - DESIGN.y)
	_content.position = Vector2(area.get_center().x - DESIGN.x / 2.0, area.position.y).round()
	_content.size = Vector2(DESIGN.x, DESIGN.y + _extra)
	_help_button.position = _content.position + Vector2(336, 8)
	# The shade behind the panels depends on the screen size.
	if not view.is_empty():
		_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not view.is_empty():
		if _help != null:
			_close_help()
			return
		if _zoomed >= 0:
			_zoomed = -1
		else:
			_quit_asked = not _quit_asked
		_redraw()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	if not referee.pausable:
		referee.detach()


## The game waits while the help is read, so nothing is missed.
func _open_help() -> void:
	_help = Help.new()
	_help.catalog = catalog
	_help.extra = _extra
	_help.position = _content.position
	_help.closed.connect(_close_help, CONNECT_DEFERRED)
	add_child(_help)
	_help_opened = Time.get_ticks_msec()
	_help_button.hide()
	get_tree().paused = referee.pausable


func _close_help() -> void:
	if _help == null:
		return
	_help.queue_free()
	_help = null
	# The countdown of a theft reads the clock: give it the paused time back.
	if referee.pausable:
		_theft_end += Time.get_ticks_msec() - _help_opened
	_help_button.show()
	get_tree().paused = false


## A tap speeds things up, but never the socks a player has to remember.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and busy \
			and _shown.is_empty() and _peeked.is_empty() \
			and not _help_button.get_global_rect().has_point(event.position):
		Engine.time_scale = FAST


func _process(_delta: float) -> void:
	if _countdown != null and is_instance_valid(_countdown):
		var seconds := theft_seconds_left()
		_countdown.value = seconds / Kit.seconds("antitheft_reaction")
		_countdown.tint_progress = _timer_tint(seconds)
	if _turn_bar != null and is_instance_valid(_turn_bar):
		var left: float = referee.turn_seconds_left()
		_turn_bar.value = left / Kit.seconds("turn")
		_turn_label.text = "%d s" % ceili(left)
		_turn_bar.tint_progress = _timer_tint(left)
		_turn_label.add_theme_color_override("font_color",
				Kit.color_of("action_strong", "steal") if left <= LAST_SECONDS
				else Kit.color("ink"))


## Multiplies the yellow of a timer bar into red at the end.
func _timer_tint(seconds: float) -> Color:
	return Color(1.0, 0.3, 0.3) if seconds <= LAST_SECONDS else Color.WHITE


func theft_seconds_left() -> float:
	return maxf(0.0, (_theft_end - Time.get_ticks_msec()) / 1000.0 * referee.speed)


# --- Updates from the referee ---


func _on_updated(new_view: Dictionary, events: Array) -> void:
	_generation += 1
	var generation := _generation
	if events.is_empty():
		_reset_choice()
		_message = ""
		_quit_asked = false
	view = new_view
	busy = true
	# The help must not hide a theft that waits for an answer.
	if _help != null and not view["theft"].is_empty() and view["theft"]["target"] == view["me"]:
		_close_help()
	_zoomed = -1
	if events.is_empty():
		_redraw()
		await get_tree().create_timer(_deal() / referee.speed, false).timeout
		if generation != _generation:
			return
	for event: Dictionary in events:
		var hold := _show_event(event)
		if hold <= 0.0:
			continue
		_redraw()
		_animate(event)
		await get_tree().create_timer(hold / referee.speed, false).timeout
		if generation != _generation:
			return
		_bubble = ""
		_peeked = ""
		_shown = {}
		_outlines.clear()
		_spot = {}
	busy = false
	_actor = -1
	Engine.time_scale = 1.0
	var theft: Dictionary = view["theft"]
	if not theft.is_empty() and theft["target"] == view["me"]:
		_theft_end = Time.get_ticks_msec() \
				+ int(Kit.seconds("antitheft_reaction") * 1000.0 / referee.speed)
	_redraw()
	_animate_rest()
	referee.resume()


## Prepares what to show for one event. Returns how long to show it, in seconds.
func _show_event(event: Dictionary) -> float:
	var me: int = view["me"]
	match event["kind"]:
		"cards_shown":
			_actor = event["player"]
			_shown = event
			_message = ""
			_outlines.clear()
			for slot: int in event["slots"]:
				_outlines.append(Vector2i(_actor, slot))
			if not str(event["family"]).is_empty():
				_spot = {"kind": "ask", "player": _actor, "cards": _outlines.duplicate(),
						"family": event["family"]}
			return Kit.seconds("shown_card")
		"marker" when event["player"] != me:
			# After a peek nobody is shown the sock: no bubble, so it cannot pass for a question.
			_actor = event["player"]
			_message = Kit.text("peek_other_mark", {"player": referee.seats()[_actor]["name"],
					"family": _family_name(event["family"])})
			_outlines = [Vector2i(_actor, event["slot"])]
			return Kit.seconds("peek_look")
		"answer", "marker":
			_actor = event["player"]
			_bubble = "yes" if event["yes"] else "no"
			var family_name: String = _family_name(event["family"])
			_message = Kit.text("marker_yes" if event["yes"] else "marker_no",
					{"family": family_name})
			_outlines = [Vector2i(_actor, event["slot"])]
			if event["kind"] == "answer" and _actor != me:
				_spot = {"kind": "ask", "player": _actor, "cards": _outlines.duplicate(),
						"family": event["family"]}
				return Kit.seconds("opponent_action")
			return Kit.seconds("answer_bubble")
		"pair_success":
			_actor = event["player"]
			_bubble = "yes"
			_message = Kit.text("pair_yes")
			return Kit.seconds("pair_success")
		"pair_fail":
			_actor = event["player"]
			_bubble = "no"
			_message = Kit.text("pair_no", {"n": event["skips"]}) if _actor == me else ""
			_outlines = [Vector2i(_actor, event["slot"]), Vector2i(_actor, event["other_slot"])]
			return Kit.seconds("answer_bubble")
		"steal_announced":
			_actor = event["thief"]
			_message = ""
			_outlines = [Vector2i(event["thief"], event["thief_slot"]),
					Vector2i(event["target"], event["target_slot"])]
			_spot = _theft_spot(event)
			return Kit.seconds("opponent_action")
		"steal_done":
			_message = Kit.text("steal_done")
			_outlines = [Vector2i(event["thief"], event["thief_slot"]),
					Vector2i(event["target"], event["target_slot"])]
			_spot = _theft_spot(event)
			return Kit.seconds("opponent_action")
		"steal_cancelled":
			_message = Kit.text("steal_cancelled")
			_spot = {"kind": "steal", "player": event["thief"], "target": event["target"],
					"cards": []}
			return Kit.seconds("opponent_action")
		"time_up":
			_actor = event["player"]
			if _actor != me:
				return 0.0
			_reset_choice()
			_message = Kit.text("time_up")
			return Kit.seconds("opponent_action")
		"peek":
			_actor = event["player"]
			_outlines = [Vector2i(_actor, event["slot"])]
			_message = ""
			if _actor == me:
				return 0.0
			_spot = _peek_spot(event)
			return referee.look_seconds()
		"card_seen":
			_peeked = event["card"]
			_spot = _peek_spot({"player": me, "slot": view["peek"]["slot"]})
			return referee.look_seconds() + 2.0 * Kit.seconds("flip_card")
		"turn_skipped":
			if event["player"] != me:
				_actor = event["player"]
				_message = ""
				return Kit.seconds("turn_skipped")
			var left: int = event["skips"]
			_message = "" if left == 0 else \
					Kit.text("turns_to_skip", {"n": left}).replace(" 1 tours", " 1 tour")
			return Kit.seconds("turn_skipped" if left == 0 else "answer_bubble")
	return 0.0


# --- Animations ---


## Plays the movement of one event on the screen that was just rebuilt.
func _animate(event: Dictionary) -> void:
	match event["kind"]:
		"cards_shown":
			# The sock leaves its place and opens in the middle.
			Audio.play("flip")
			for i in _large.size():
				var from: Control = _cards[Vector2i(event["player"], event["slots"][i])]
				Anim.pop(_large[i], Kit.seconds("flip_card"))
				Anim.slide(_large[i], from.position + from.size / 2.0 - _large[i].size / 2.0,
						Kit.seconds("flip_card"), 0.0, false)
		"answer", "marker":
			Audio.play("yes" if event["yes"] else "no")
			if _bubble_node != null:
				Anim.pop(_bubble_node, Kit.seconds("your_turn"))
			_drop_marker(Vector2i(event["player"], event["slot"]), event["family"])
		"pair_success":
			Audio.play("pair")
			_vibrate()
			for slot: int in [event["slot"], event["other_slot"]]:
				Anim.flip(_cards[Vector2i(event["player"], slot)], BACK, Kit.seconds("flip_card"))
		"pair_fail":
			Audio.play("no")
			if _bubble_node != null:
				Anim.pop(_bubble_node, Kit.seconds("your_turn"))
			for slot: int in [event["slot"], event["other_slot"]]:
				Anim.shake(_cards[Vector2i(event["player"], slot)], Kit.seconds("pair_fail"))
			if _skip_badges.has(event["player"]):
				Anim.pop(_skip_badges[event["player"]], Kit.seconds("your_turn"),
						Kit.seconds("pair_fail"))
		"steal_announced":
			Audio.play("steal")
			_vibrate()
			_run_across()
		"steal_done":
			Audio.play("flip")
			_swap(Vector2i(event["thief"], event["thief_slot"]),
					Vector2i(event["target"], event["target_slot"]))
		"steal_cancelled":
			Audio.play("antitheft")
			_block_theft()
		"peek":
			if event["player"] != view["me"]:
				Anim.hop(_cards[Vector2i(event["player"], event["slot"])],
						Kit.seconds("flip_card") * 2.0)
		"card_seen":
			Audio.play("flip")
			Anim.peek(_large[0], "cards/large/back-sock.webp", Kit.seconds("flip_card"),
					referee.look_seconds())
		"turn_skipped":
			_hop_skips(event["player"], event["skips"])


## Movements once every event has been shown.
func _animate_rest() -> void:
	if view["finished"]:
		_celebrate()
		return
	if my_turn() and mode.is_empty() and _bubble_node != null:
		Anim.pop(_bubble_node, Kit.seconds("your_turn"))


## New game: the socks slide one by one from the middle. Returns the time it takes.
func _deal() -> float:
	var between := Kit.seconds("deal_between_cards")
	var count: int = view["players"].size()
	var middle := Vector2(DESIGN.x / 2.0 - 28.0, _mid(390))
	for place: Vector2i in _cards:
		var card: Control = _cards[place]
		var order := place.y * count + place.x
		Anim.slide(card, middle, Kit.seconds("flip_card"), order * between)
		if place.x == 0:
			card.create_tween().tween_callback(Audio.play.bind("flip")).set_delay(order * between)
	return _cards.size() * between + Kit.seconds("flip_card")


func _drop_marker(place: Vector2i, id: String) -> void:
	var marker: Control = _cards[place].get_node_or_null("marker_%s" % id)
	if marker == null:
		return
	Audio.play("marker")
	Anim.slide(marker, marker.position - Vector2(0, 40), Kit.seconds("place_marker"))


func _vibrate() -> void:
	if Settings.read("vibration"):
		Input.vibrate_handheld(60)


## The two socks cross, face down, with their markers.
func _swap(a: Vector2i, b: Vector2i) -> void:
	var first: Control = _cards[a]
	var second: Control = _cards[b]
	var first_from := second.position
	var second_from := first.position
	first.z_index = 1
	second.z_index = 1
	Anim.slide(first, first_from, Kit.seconds("steal_swap"), 0.0, false)
	Anim.slide(second, second_from, Kit.seconds("steal_swap"), 0.0, false)


## The masked sock runs across the screen.
func _run_across() -> void:
	if Anim.reduced():
		return
	var sock := Kit.image(_content, "logo/runaway.png", Rect2(400, _mid(340), 150, 114))
	sock.z_index = 8
	Anim.slide(sock, Vector2(-170, sock.position.y), Kit.seconds("steal_announce"), 0.0, false)


## A padlock falls on the Steal card, which shakes and leaves.
func _block_theft() -> void:
	var card := Kit.image(_content, "cards/steal.webp", Rect2(140, _mid(330), 110, 154))
	card.material = Card.corners()
	card.z_index = 8
	var lock := Kit.image(_content, "icons/antitheft.png", Rect2(155, _mid(365), 80, 80))
	lock.z_index = 9
	var part := Kit.seconds("antitheft") / 2.0
	Anim.slide(lock, lock.position - Vector2(0, 220), part)
	for node: Control in [card, lock]:
		Anim.shake(node, part / 2.0, part)
		var tween := node.create_tween()
		tween.tween_interval(part * 1.8)
		tween.tween_property(node, "modulate:a", 0.0, part / 2.0)


## The counter jumps as it goes down by one.
func _hop_skips(player: int, left: int) -> void:
	if left > 0:
		if _skip_badges.has(player):
			Anim.hop(_skip_badges[player], Kit.seconds("turn_skipped"))
		return
	# Last turn skipped: show the old counter leaving.
	var badge := Kit.image(_content, "interface/turns-to-skip-1.png", _skip_rect(player))
	Anim.hop(badge, Kit.seconds("turn_skipped"))
	badge.create_tween().tween_property(badge, "modulate:a", 0.0, Kit.seconds("turn_skipped"))


## End of the game: the banner comes down, then the winning socks hop in.
func _celebrate() -> void:
	var won: bool = view["me"] in view["winners"]
	Audio.play("win" if won else "lose")
	if _large.is_empty():
		return
	var banner := _large[0]
	Anim.slide(banner, banner.position - Vector2(0, 400),
			Kit.seconds("victory" if won else "defeat"), 0.0, won)
	for i in range(1, _large.size()):
		Anim.pop(_large[i], Kit.seconds("your_turn"), Kit.seconds("victory") * 0.4 + i * 0.12)


func _family_name(id: String) -> String:
	return catalog.family_names[id]


# --- Choices of the human player ---


func _reset_choice() -> void:
	mode = ""
	own_slots.clear()
	target = -1
	target_slot = -1
	family = ""


func my_turn() -> bool:
	return not busy and not view["finished"] and view["theft"].is_empty() \
			and view["current"] == view["me"]


func marking() -> bool:
	return my_turn() and not view["peek"].is_empty()


func choose_mode(new_mode: String) -> void:
	_reset_choice()
	mode = new_mode
	_message = ""
	_redraw()


## A tap on a small line shows it large; the choice is then made on the large cards.
func tap_card(player: int, slot: int) -> void:
	if player != view["me"] and _compact() and _zoomed < 0:
		_zoomed = player
		_redraw()
		return
	if not my_turn() or mode.is_empty():
		return
	if player == view["me"]:
		if slot in own_slots:
			own_slots.erase(slot)
		else:
			own_slots.append(slot)
			if own_slots.size() > (2 if mode == "pair" else 1):
				own_slots.pop_front()
	elif mode == "steal" and not own_slots.is_empty():
		target = player
		target_slot = slot
		_zoomed = -1
	_play_or_redraw()


func choose_family(id: String) -> void:
	family = id
	_play_or_redraw()


## As with real cards, there is no confirm button: a complete choice is played.
func _play_or_redraw() -> void:
	if can_confirm():
		confirm()
	else:
		_redraw()


func can_confirm() -> bool:
	if marking():
		return not family.is_empty()
	match mode:
		"ask":
			return own_slots.size() == 1 and not family.is_empty()
		"pair":
			return own_slots.size() == 2
		"steal":
			return own_slots.size() == 1 and target >= 0
		"peek":
			return own_slots.size() == 1
	return false


func confirm() -> void:
	if not can_confirm():
		return
	var action: Dictionary = {}
	if marking():
		action = {"type": "mark", "family": family}
	else:
		match mode:
			"ask":
				action = {"type": "ask", "slot": own_slots[0], "family": family}
			"pair":
				action = {"type": "propose_pair", "slot": own_slots[0],
						"other_slot": own_slots[1]}
			"steal":
				action = {"type": "steal", "slot": own_slots[0], "target": target,
						"target_slot": target_slot}
			"peek":
				action = {"type": "peek", "slot": own_slots[0]}
	_send(action)


func _send(action: Dictionary) -> void:
	_reset_choice()
	_message = ""
	var error: String = referee.send(action)
	if not error.is_empty():
		_redraw()
		if _guided():
			_toast(Kit.text(error))
		else:
			push_warning("Action refused: " + error)


## True in the tutorial: instructions are shown and nothing is timed.
func _guided() -> bool:
	return "GUIDED" in referee


func _hint() -> String:
	return referee.hint() if _guided() and not busy and not view["finished"] else ""


# --- Tutorial guide ---


## The touches of the move asked for, as pictures (components/tutorial_steps.gd).
func _tutorial_steps() -> Control:
	var asked: Dictionary = referee.asked()
	var type: String = asked["type"]
	var me: int = view["me"]
	var wanted: String = "pair" if type == "propose_pair" else type
	var steps: Array = []
	var done: Array[bool] = []
	if type == "mark":
		steps.append(_family_step(asked["family"]))
		done.append(false)
	elif type == "peek":
		steps.append({"kind": "card", "image": "cards/wink.webp",
				"caption": catalog.cards["wink"]["name"]})
		done.append(mode == wanted)
	elif type == "steal":
		steps.append({"kind": "card", "image": "cards/steal.webp",
				"caption": catalog.cards["steal"]["name"]})
		done.append(mode == wanted)
	else:
		steps.append({"kind": "button", "color": Kit.color_of("action", wanted),
				"label": "Demander" if type == "ask" else "Proposer\nune paire",
				"caption": ""})
		done.append(mode == wanted)
	if asked.has("slot") and type != "mark":
		var places: Array = [asked["slot"]]
		var named := Kit.text("tutorial_your", {"n": _nth(asked["slot"])})
		var chosen: bool = asked["slot"] in own_slots
		if asked.has("other_slot"):
			places.append(asked["other_slot"])
			named = Kit.text("tutorial_your_two",
					{"n": _nth(asked["slot"]), "m": _nth(asked["other_slot"])})
			chosen = chosen and asked["other_slot"] in own_slots
		steps.append(_socks_step(me, places, named, wanted))
		done.append(mode == wanted and chosen)
	if type == "ask":
		steps.append(_family_step(asked["family"]))
		done.append(false)
	elif type == "steal":
		var other: String = referee.seats()[asked["target"]]["name"]
		steps.append(_socks_step(asked["target"], [asked["target_slot"]],
				Kit.text("tutorial_their", {"n": _nth(asked["target_slot"]),
				"player": other}), wanted))
		done.append(false)
	var current := done.find(false)
	return TutorialSteps.build(steps, steps.size() if current < 0 else current)


func _socks_step(player: int, places: Array, caption: String, action: String) -> Dictionary:
	return {"kind": "socks", "avatar": referee.seats()[player]["avatar"], "places": places,
			"count": view["players"][player]["slots"].size(), "caption": caption,
			"color": _action_color(action)}


func _family_step(id: String) -> Dictionary:
	return {"kind": "family", "image": "buttons/family-%s-normal.png" % id}


func _action_color(action: String) -> Color:
	return Kit.color_of("action_strong", action)


## "1re", "2e"... for the place of a sock, counted from 0.
func _nth(slot: int) -> String:
	return "1re" if slot == 0 else "%de" % (slot + 1)


## An edge and a bouncing arrow on the thing to touch next.
func _draw_guide() -> void:
	if not _guided() or busy or view["finished"] or _quit_asked:
		return
	var node := _guide_target()
	if node == null:
		return
	var rect: Rect2 = _content.get_global_transform().affine_inverse() * node.get_global_rect()
	# Drawn like the rest of the interface: see images/interface/guide-*.png.
	var ring := Kit.frame(_content, "interface/guide-ring.png", rect.grow(7), 90, 5.0)
	ring.z_index = 10
	var arrow := Sprite2D.new()
	arrow.texture = Kit.texture("interface/guide-arrow.png")
	arrow.scale = Vector2.ONE * GUIDE_ARROW_SCALE
	# Leans, and moves, around the tip at the bottom middle of the drawing.
	arrow.offset = Vector2(0, -arrow.texture.get_height() / 2.0 + 20)
	arrow.rotation = GUIDE_TILT
	var tip := Vector2(rect.get_center().x, rect.position.y - 2)
	arrow.position = tip
	arrow.z_index = 11
	_content.add_child(arrow)
	if not Anim.reduced():
		var back := tip + Vector2(0, -10).rotated(GUIDE_TILT)
		var tween := arrow.create_tween().set_loops()
		tween.tween_property(arrow, "position", back, 0.4).set_trans(Tween.TRANS_SINE)
		tween.tween_property(arrow, "position", tip, 0.4).set_trans(Tween.TRANS_SINE)


## The next touch towards the move the tutorial asks for.
func _guide_target() -> Control:
	var asked: Dictionary = referee.asked()
	if asked.is_empty():
		return null
	var me: int = view["me"]
	match asked["type"]:
		"answer_steal":
			return _find("antitheft")
		"mark":
			return _find("family-" + asked["family"])
	# The button or card that starts this move, or "Annuler" after another one.
	var wanted: String = "pair" if asked["type"] == "propose_pair" else asked["type"]
	if mode != wanted:
		if not mode.is_empty():
			return _find("cancel")
		var starts: Dictionary = {"ask": "ask", "pair": "pair", "steal": "hand_steal",
				"peek": "hand_wink"}
		return _find(starts[wanted])
	for key: String in ["slot", "other_slot"]:
		if asked.has(key) and not asked[key] in own_slots:
			return _cards[Vector2i(me, asked[key])]
	if wanted == "ask":
		return _find("family-" + asked["family"])
	if wanted == "steal":
		return _cards[Vector2i(asked["target"], asked["target_slot"])]
	return null


func _find(node_name: String) -> Control:
	return _content.find_child(node_name, true, false)


# --- Drawing ---


func _redraw() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_countdown = null
	_turn_bar = null
	_cards.clear()
	_skip_badges.clear()
	_large.clear()
	_bubble_node = null
	_help_button.visible = _help == null and not (view["finished"] and not busy)
	_draw_top()
	var me: int = view["me"]
	for i in range(1, view["players"].size()):
		var seat: int = (me + i) % int(view["players"].size())
		_draw_opponent(seat, _seat_y(seat))
	_draw_own_area()
	_draw_spot()
	_draw_middle()
	_draw_bottom()
	_draw_overlays()
	_draw_guide()


## Top of a bottom element, and of a middle element, on this screen.
func _low(y: float) -> float:
	return y + _extra


func _mid(y: float) -> float:
	return y + _extra / 2.0


func _draw_top() -> void:
	Kit.button(_content, "round-menu", Rect2(10, 8, 44, 47), "Menu", func() -> void:
		_quit_asked = true
		_redraw())
	if view["finished"] or not view["theft"].is_empty() or view["current"] != view["me"] \
			or _guided():
		return
	_turn_bar = TextureProgressBar.new()
	_turn_bar.texture_under = Kit.texture("interface/timer.png")
	_turn_bar.texture_progress = Kit.texture("interface/timer-full.png")
	_turn_bar.max_value = 1.0
	_turn_bar.step = 0.0
	_turn_bar.position = Vector2(72, 19)
	_turn_bar.scale = Vector2.ONE * 0.16
	_turn_bar.value = referee.turn_seconds_left() / Kit.seconds("turn")
	_content.add_child(_turn_bar)
	_turn_label = Kit.label(_content, "%d s" % ceili(referee.turn_seconds_left()),
			Rect2(260, 17, 60, 28),
			Sheet.size_of("subtitle"))


func _theft_spot(theft: Dictionary) -> Dictionary:
	return {"kind": "steal", "player": theft["thief"], "target": theft["target"],
			"cards": [Vector2i(theft["thief"], theft["thief_slot"]),
					Vector2i(theft["target"], theft["target_slot"])]}


func _peek_spot(peek: Dictionary) -> Dictionary:
	return {"kind": "peek", "player": peek["player"],
			"cards": [Vector2i(peek["player"], peek["slot"])]}


## The question, theft or peek on screen now. A theft stays lit while it waits for its
## answer, and the sock of an opponent while they look at it.
func _spotlight() -> Dictionary:
	if view["finished"] or _zoomed >= 0 or _quit_asked:
		return {}
	var theft: Dictionary = view["theft"]
	if _spot.is_empty() and not busy and not theft.is_empty() and theft["target"] != view["me"]:
		return _theft_spot(theft)
	var peek: Dictionary = view["peek"]
	if _spot.is_empty() and not busy and not peek.is_empty() and peek["player"] != view["me"]:
		return _peek_spot(peek)
	return _spot


func _spot_color(spot: Dictionary) -> Color:
	return Kit.color_of("action_strong", spot["kind"])


## The socks concerned grow and pulse with a thick edge. A theft links them with an arrow.
func _draw_spot() -> void:
	var spot := _spotlight()
	if spot.is_empty():
		return
	var color := _spot_color(spot)
	var places: Array = spot["cards"]
	for place: Vector2i in places:
		var card: Control = _cards[place]
		card.pivot_offset = card.size / 2.0
		card.z_index = 2
		card.scale = Vector2.ONE * 1.18
		_edge(card, color, 4)
		if not Anim.reduced():
			var tween := card.create_tween().set_loops()
			tween.tween_property(card, "scale", Vector2.ONE * 1.3, 0.35)
			tween.tween_property(card, "scale", Vector2.ONE * 1.18, 0.35)
	if places.size() == 2 and spot["kind"] == "steal":
		var a: Control = _cards[places[0]]
		var b: Control = _cards[places[1]]
		_draw_arrow(a.position + a.size / 2.0, b.position + b.size / 2.0,
				a.size.y * 0.6, color)


## A two-headed arrow between two socks, stopping at their edges.
func _draw_arrow(from: Vector2, to: Vector2, margin: float, color: Color) -> void:
	var along := (to - from).normalized()
	var start := from + along * margin
	var end := to - along * margin
	var line := Line2D.new()
	line.points = PackedVector2Array([start + along * 8.0, end - along * 8.0])
	line.width = 6.0
	line.default_color = color
	line.antialiased = true
	line.z_index = 3
	_content.add_child(line)
	for tip: Array in [[start, -along], [end, along]]:
		var point: Vector2 = tip[0]
		var way: Vector2 = tip[1]
		var head := Polygon2D.new()
		head.polygon = PackedVector2Array([point,
				point - way * 14.0 + way.orthogonal() * 10.0,
				point - way * 14.0 - way.orthogonal() * 10.0])
		head.color = color
		head.z_index = 3
		_content.add_child(head)


## The box of a player is coloured on their turn: the only accent of the table.
func _draw_frame(seat: int, rect: Rect2) -> void:
	var playing: bool = not view["finished"] and _playing_seat() == seat
	var panel := Kit.panel(_content, rect, Kit.color("seat_active" if playing else "seat"))
	var spot := _spotlight()
	if not spot.is_empty() and (seat == spot["player"] or seat == spot.get("target", -1)):
		var box := Kit.box(Kit.color("seat_active" if seat == spot["player"] else "seat"))
		box.set_border_width_all(3)
		box.border_color = _spot_color(spot)
		panel.add_theme_stylebox_override("panel", box)


func _playing_seat() -> int:
	return _actor if busy and _actor >= 0 else int(view["current"])


## From 3 opponents, the lines get smaller.
func _compact() -> bool:
	return view["players"].size() > 3


func _row_height() -> float:
	if not _compact():
		return PANEL_HEIGHT
	return 78.0 if view["players"].size() == 4 else 64.0


func _row_gap() -> float:
	return 4.0 if _compact() else PANEL_GAP


func _seat_y(seat: int) -> float:
	var rank := posmod(seat - int(view["me"]), view["players"].size()) - 1
	return PANEL_TOP + rank * (_row_height() + _row_gap())


## Bottom of the last opponent.
func _opponents_bottom() -> float:
	return PANEL_TOP + (view["players"].size() - 1) * (_row_height() + _row_gap())


func _skip_rect(seat: int) -> Rect2:
	if seat == view["me"]:
		return Rect2(346, _low(590), 28, 31)
	if _compact():
		return Rect2(8, _seat_y(seat), 24, 26)
	return Rect2(50, _seat_y(seat) + 6, 28, 31)


## One box per opponent: avatar and name on the left, socks, and the cards played.
func _draw_opponent(seat: int, y: float) -> void:
	var info: Dictionary = referee.seats()[seat]
	var player: Dictionary = view["players"][seat]
	_draw_frame(seat, Rect2(8, y, 374, _row_height()))
	if not _compact():
		Kit.image(_content, "avatars/%s.png" % info["avatar"], Rect2(20, y + 12, 44, 44))
		Kit.label(_content, info["name"], Rect2(10, y + 57, 64, 22), 16)
		# Clear of a sock that grows to stand out.
		_draw_played(player, Vector2(80, y + 1), "paper")
		_draw_line(seat, Rect2(80, y + 32, 45, 63), 49.0, 20)
	else:
		var tall: bool = view["players"].size() == 4
		var card := Vector2(42, 59) if tall else Vector2(36, 50)
		var face := 34.0 if tall else 28.0
		Kit.image(_content, "avatars/%s.png" % info["avatar"],
				Rect2(42 - face / 2.0, y + 4, face, face))
		Kit.label(_content, info["name"], Rect2(10, y + _row_height() - 25, 64, 22), 16)
		_draw_line(seat, Rect2(Vector2(76, y + (_row_height() - card.y) / 2.0 - 2), card),
				card.x + 3.0, 17)
		# Cards played, one under the other on the right.
		var line := 0
		for id: String in ACTION_ICONS:
			var count: int = player["used"].count(id)
			if count == 0:
				continue
			var spot := Vector2(334, y + 3 + line * (_row_height() - 6) / 3.0)
			Kit.image(_content, "icons/%s.png" % ACTION_ICONS[id], Rect2(spot, Vector2(18, 18)))
			Kit.label(_content, "×%d" % count, Rect2(spot + Vector2(20, -1), Vector2(24, 20)), 16)
			line += 1
	var spot := Rect2(56, y + 4, 18, 26) if _compact() else Rect2(54, y + 30, 22, 31)
	_draw_hand_count(player["action_count"], spot)
	_draw_skips(seat, _skip_rect(seat))


## A small card back with the number of action cards an opponent holds.
func _draw_hand_count(count: int, rect: Rect2) -> void:
	Kit.image(_content, "cards/back-action.webp", rect).material = Card.corners(true)
	var tag := Rect2(rect.position + Vector2(rect.size.x / 2.0 - 4.0, rect.size.y - 18.0),
			Vector2(18, 20))
	var paper := Kit.panel(_content, tag, Kit.color("paper"))
	paper.add_theme_stylebox_override("panel", Kit.box(Kit.color("paper"), 1, 6))
	Kit.label(_content, str(count), tag.grow_individual(3, 3, 3, 3), 16)


func _draw_own_area() -> void:
	var me: int = view["me"]
	var info: Dictionary = referee.seats()[me]
	var player: Dictionary = view["players"][me]
	_draw_frame(me, Rect2(8, _low(OWN_TOP), 374, 164))
	Kit.image(_content, "avatars/%s.png" % info["avatar"], Rect2(20, _low(584), 36, 36))
	Kit.label(_content, info["name"], Rect2(6, _low(619), 64, 22), 16)
	_draw_played(player, Vector2(72, _low(592)), "paper")
	_draw_skips(me, _skip_rect(me))
	_draw_line(me, Rect2(13, _low(648), 55, 77), 61.8, 22)


## Action cards already played stay visible to everyone: one tag per kind, with its number.
func _draw_played(player: Dictionary, at: Vector2, fill: String) -> void:
	if player["used"].is_empty():
		return
	Kit.label(_content, Kit.text("played_cards"), Rect2(at, Vector2(116, 24)), 16,
			HORIZONTAL_ALIGNMENT_LEFT)
	var x := at.x + 118.0
	for card: String in ACTION_ICONS:
		var count: int = player["used"].count(card)
		if count == 0:
			continue
		Kit.panel(_content, Rect2(x, at.y, 50, 24), Kit.color(fill))
		Kit.image(_content, "icons/%s.png" % ACTION_ICONS[card], Rect2(x + 3, at.y + 1, 22, 22))
		Kit.label(_content, "×%d" % count, Rect2(x + 25, at.y, 23, 24), 16)
		x += 54.0


func _draw_skips(seat: int, rect: Rect2) -> void:
	var skips: int = view["players"][seat]["skips"]
	if skips > 0:
		_skip_badges[seat] = Kit.image(_content,
				"interface/turns-to-skip-%d.png" % mini(skips, 4), rect)


func _draw_line(seat: int, first: Rect2, step: float, marker: float) -> void:
	var me: int = view["me"]
	var slots: Array = view["players"][seat]["slots"]
	for i in slots.size():
		var rect := Rect2(first.position + Vector2(i * step, 0), first.size)
		var chosen := (seat == me and i in own_slots) or (seat == target and i == target_slot)
		if chosen:
			rect.position.y -= 8
		var place := Vector2i(seat, i)
		var card := Card.new()
		card.name = "card_%d_%d" % [seat, i]
		_content.add_child(card)
		# A winning pair stays face up where it was, out of play.
		var won: Variant = view["players"][seat]["laid"][i]
		var sock: Variant = slots[i] if won == null else {"card": won, "markers": []}
		card.setup(catalog, sock, rect, marker, chosen or Vector2i(seat, i) in _outlines)
		if won != null:
			card.disabled = true
		card.pressed.connect(tap_card.bind(seat, i))
		_cards[place] = card
		# A sock that was just chosen rises.
		if chosen and place not in _lifted:
			_lifted.append(place)
			Anim.slide(card, card.position + Vector2(0, 8), Kit.seconds("selection"))
		elif not chosen:
			_lifted.erase(place)


## An instruction: plain text, without paper.
func _center_text(value: String, y: float) -> void:
	_center_label(value, y, "text")


func _center_label(value: String, y: float, role: String) -> void:
	Kit.label(_content, value, Rect2(16, y - 8, 358, 52), Sheet.size_of(role))


## Something that happened: the same paper every time.
func _event(value: String, y: float) -> Control:
	return Sheet.build(_content, "message", Vector2(DESIGN.x / 2.0, y),
			[{"text": value, "role": "text"}])


## Height of the middle of the free space, shifted by "offset".
func _center(offset: float) -> float:
	return (_opponents_bottom() + _low(OWN_TOP)) / 2.0 + offset


## The space between the opponents and the player: the only place for messages.
func _draw_middle() -> void:
	var me: int = view["me"]
	# The shown socks take this space.
	if view["finished"] or not _shown.is_empty():
		return
	var spot := _spotlight()
	# My own peek has the open card as its message.
	if not spot.is_empty() and not (spot["kind"] == "peek" and spot["player"] == me):
		_draw_spot_title(spot)
		return
	if not _bubble.is_empty():
		_bubble_node = Kit.image(_content, "interface/bubble-%s.png" % _bubble,
				Rect2(130, _center(-80), 130, 84))
		if not _message.is_empty():
			# Below the tail of the bubble.
			Sheet.build(_content, "message", Vector2(DESIGN.x / 2.0, _center(12)),
					[{"text": _message, "role": "text"}], "", true)
		return
	if busy:
		if not _message.is_empty():
			_event(_message, _center(-10))
		elif _actor >= 0 and _actor != me:
			_center_text(Kit.text("turn_of",
					{"player": referee.seats()[_actor]["name"]}), _center(-30))
		return
	var hint := _hint()
	if not hint.is_empty():
		var parts: Array = [{"text": hint, "role": "text"}]
		# A theft is answered in its alert: there is no row of pictures for it.
		if referee.asked()["type"] != "answer_steal":
			var steps := _tutorial_steps()
			parts.append({"node": steps, "size": steps.size})
		Sheet.build(_content, "message", Vector2(DESIGN.x / 2.0, _opponents_bottom() + 4),
				parts, "", true)
		if marking() or (my_turn() and mode == "ask"):
			_draw_families()
		return
	if marking():
		_center_text(Kit.text("peek_mark"), _center(-70))
		_draw_families()
	elif my_turn():
		match mode:
			"":
				_bubble_node = Kit.image(_content, "interface/your-turn.png",
						Rect2(129, _center(-44), 132, 47))
				_center_text(Kit.text("turn_hint"), _center(16))
			"ask":
				var key := "ask_choose_card" if own_slots.is_empty() \
						else "ask_choose_family"
				_center_text(Kit.text(key), _center(-70))
				_draw_families()
			"pair":
				_center_text(Kit.text("pair_choose"), _center(-20))
			"steal":
				_center_text(Kit.text("steal_choose_own" if own_slots.is_empty()
						else "steal_choose_other"), _center(-36))
				if not own_slots.is_empty() and _compact():
					_center_label(Kit.text("steal_tap_line"), _center(8), "minimum")
			"peek":
				_center_text(Kit.text("peek_choose"), _center(-20))
	elif view["theft"].is_empty():
		_center_text(Kit.text("turn_of",
				{"player": referee.seats()[view["current"]]["name"]}), _center(-20))


## Who does what, in one message above the answer.
func _draw_spot_title(spot: Dictionary) -> void:
	var me: int = view["me"]
	var parts: Array = []
	var icon := "icons/%s.png" % spot["kind"]
	if spot["kind"] == "ask":
		parts = _question_parts(spot["player"], spot["family"])
		icon = "markers/%s-yes.png" % spot["family"]
	else:
		var player: String = referee.seats()[spot["player"]]["name"]
		var title := Kit.text("peek_by", {"player": player})
		if spot["kind"] == "steal":
			var target: String = referee.seats()[spot["target"]]["name"]
			if spot["target"] == me:
				title = Kit.text("steals_you", {"player": player})
			elif spot["player"] == me:
				title = Kit.text("you_steal", {"player": target})
			else:
				title = Kit.text("steal_by", {"player": player, "target": target})
		parts = [{"text": title, "role": "subtitle"}]
	if _bubble.is_empty() and not _message.is_empty():
		parts.append({"text": _message, "role": "minimum"})
	var sheet := Sheet.build(_content, "message", Vector2(DESIGN.x / 2.0, _center(-34)),
			parts, icon)
	sheet.z_index = 4
	if not _bubble.is_empty():
		_bubble_node = Kit.image(_content, "interface/bubble-%s.png" % _bubble,
				Rect2(145, sheet.position.y + sheet.size.y + 4, 100, 65))
		_bubble_node.z_index = 4


## A question: who asks, then the family large, in capitals and in the colour of
## the question: the one accent of the message.
func _question_parts(player: int, family_id: String) -> Array:
	return [
		{"text": Kit.text("ask_by", {"player": referee.seats()[player]["name"]}),
				"role": "text"},
		{"text": Kit.text("ask_family", {"family": _family_name(family_id).to_upper()}),
				"role": "display",
				"color": Kit.color_of("action_strong", "ask").darkened(0.15)},
	]


## At the bottom: on the left what needs no card, on the right the cards in hand.
func _draw_bottom() -> void:
	var first := Rect2(8, _low(742), 118, 48)
	var second := Rect2(8, _low(794), 118, 48)
	var both := first.merge(second)
	var mine: Dictionary = view["players"][view["me"]]
	if marking():
		Kit.soft_button(_content, "stay_silent", both, Kit.text("peek_stay_silent"), "",
				_send.bind({"type": "mark", "family": ""}))
	elif my_turn() and not mode.is_empty():
		Kit.soft_button(_content, "cancel", both, "Annuler", "", choose_mode.bind(""))
	else:
		var socks: int = mine["slots"].filter(
				func(slot: Variant) -> bool: return slot != null).size()
		var ask_tint := Kit.color_of("action", "ask") if _guided() else Color.WHITE
		var pair_tint := Kit.color_of("action", "pair") if _guided() else Color.WHITE
		Kit.soft_button(_content, "ask", first, "Demander", "", choose_mode.bind("ask"),
				my_turn(), ask_tint)
		Kit.soft_button(_content, "pair", second, "Proposer\nune paire", "",
				choose_mode.bind("pair"), my_turn() and socks >= 2, pair_tint)
	_draw_hand(mine["hand"])


## The action cards held, as on a real table: one small fan per kind. A card played
## leaves the hand. A tap on a Steal or on the Wink plays it.
func _draw_hand(hand: Dictionary) -> void:
	const CARD := Vector2(60, 84)
	const OVERLAP := 11.0
	const GAP := 8.0
	var kinds: Array = ACTION_ICONS.keys().filter(
			func(id: String) -> bool: return hand[id] > 0)
	var width := -GAP
	for id: String in kinds:
		width += CARD.x + (hand[id] - 1) * OVERLAP + GAP
	# Centred beside the buttons, but never past the margin of a full hand.
	var x := minf(258.0 - width / 2.0, 382.0 - width)
	for id: String in kinds:
		var action: String = ACTION_ICONS[id]
		var group := Rect2(x, _low(752), CARD.x + (hand[id] - 1) * OVERLAP, CARD.y)
		var chosen := mode == action and my_turn()
		if chosen:
			group.position.y -= 8
		var playable := id != "antitheft" and my_turn() and not marking()
		var cards: Array[Control] = []
		for i in int(hand[id]):
			var card := Kit.image(_content, "cards/%s.webp" % catalog.cards[id]["image"]
					.get_file().get_basename(),
					Rect2(group.position + Vector2(i * OVERLAP, 0), CARD))
			card.material = Card.corners(true)
			cards.append(card)
		if chosen:
			_edge(cards.back(), Kit.color("selection"), 5)
		var press := Button.new()
		press.name = "hand_" + id
		press.flat = true
		press.focus_mode = Control.FOCUS_NONE
		press.accessibility_name = "%s, %d" % [catalog.cards[id]["name"], hand[id]]
		for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			press.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		press.position = group.position
		press.size = group.size
		_content.add_child(press)
		if playable:
			press.pressed.connect(choose_mode.bind(action))
		else:
			# Not now: the cards only shake.
			press.pressed.connect(func() -> void:
				for card: Control in cards:
					Anim.shake(card, Kit.seconds("pair_fail"))
				if not marking():
					_toast(Kit.text("antitheft_hint" if id == "antitheft" else "wait_turn")))
		x += group.size.x + GAP


## A short message above the hand, which leaves by itself.
func _toast(value: String) -> void:
	var old := _content.get_node_or_null("toast")
	if old != null:
		_content.remove_child(old)
		old.queue_free()
	var sheet := _event(value, _low(700))
	sheet.name = "toast"
	sheet.z_index = 6
	var tween := sheet.create_tween()
	tween.tween_interval(Kit.seconds("opponent_action"))
	tween.tween_property(sheet, "modulate:a", 0.0, Kit.seconds("your_turn"))
	tween.tween_callback(sheet.queue_free)


## A thick coloured edge around a card.
func _edge(card: Control, color: Color, width: int) -> void:
	var box := Kit.box(Color.TRANSPARENT, 0, 8)
	box.set_border_width_all(width)
	box.border_color = color
	var edge := Panel.new()
	edge.add_theme_stylebox_override("panel", box)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.position = Vector2(-2, -2)
	edge.size = card.size + Vector2(4, 4)
	card.add_child(edge)


func _draw_families() -> void:
	for i in catalog.families.size():
		var id := catalog.families[i]
		# Lower in the tutorial: its instructions are taller than a message.
		var rect := Rect2(12 + i * 75, _center(24 if _guided() else -8), 66, 80)
		if family == id:
			rect.position.y -= 8
		Kit.button(_content, "family-" + id, rect, _family_name(id), choose_family.bind(id))


## Darkens the screen from the height "from" down to the bottom.
func _dim(from: float = -1.0) -> void:
	var shade := ColorRect.new()
	shade.color = Color(Kit.color("ink"), 0.55)
	var top := -_content.position.y if from < 0.0 else from
	shade.position = Vector2(-_content.position.x, top)
	shade.size = Vector2(size.x, size.y - _content.position.y - top)
	_content.add_child(shade)


func _draw_overlays() -> void:
	var me: int = view["me"]
	var theft: Dictionary = view["theft"]
	if not _peeked.is_empty():
		_draw_peek()
	elif not _shown.is_empty():
		_draw_shown()
	elif view["finished"] and not busy:
		_draw_end()
	elif not busy and not theft.is_empty() and theft["target"] == me:
		_draw_alert(theft)
	elif _zoomed >= 0:
		_draw_zoom()
	if _quit_asked:
		_draw_quit()


## The line of one opponent, large. While stealing, a card is chosen here.
func _draw_zoom() -> void:
	_dim()
	var close := func() -> void:
		_zoomed = -1
		_redraw()
	var choosing := my_turn() and mode == "steal" and not own_slots.is_empty()
	Sheet.surface(_content, "dialog", Rect2(16, _mid(160), 358, 478 if choosing else 424))
	Kit.label(_content, referee.seats()[_zoomed]["name"], Rect2(70, _mid(184), 250, 44),
			Sheet.size_of("title"))
	Kit.button(_content, "round-close", Rect2(306, _mid(182), 44, 47), "Fermer", close)
	var player: Dictionary = view["players"][_zoomed]
	for i in player["slots"].size():
		var card := Card.new()
		_content.add_child(card)
		var won: Variant = player["laid"][i]
		var sock: Variant = player["slots"][i] if won == null else {"card": won, "markers": []}
		var rect := Rect2(40 + (i % 3) * 108, _mid(246) + (i / 3) * 165, 94, 131)
		card.setup(catalog, sock, rect, 34, _zoomed == target and i == target_slot)
		card.disabled = won != null or sock == null
		card.pressed.connect(tap_card.bind(_zoomed, i))
	if choosing:
		Kit.label(_content, Kit.text("steal_choose_other"), Rect2(40, _mid(576), 310, 36),
				Sheet.size_of("text"))


func _draw_peek() -> void:
	_dim()
	_draw_large_card(_peeked, Rect2(75, _mid(240), 240, 335))
	Sheet.build(_content, "message", Vector2(DESIGN.x / 2.0, _mid(190)),
			[{"text": Kit.text("peek_only_you"), "role": "subtitle"}], "icons/peek.png")


## An opponent asks about a sock or proposes a pair: the socks open in the middle of
## the screen. The opponents stay lit, so everyone sees which place it is.
func _draw_shown() -> void:
	var below := _opponents_bottom()
	_dim(below - 2.0)
	var player: String = referee.seats()[_shown["player"]]["name"]
	var asked: String = _shown["family"]
	var parts: Array = [{"text": Kit.text("pair_shown", {"player": player}), "role": "subtitle"}]
	var icon := "icons/pair.png"
	if not asked.is_empty():
		parts = _question_parts(_shown["player"], asked)
		icon = "markers/%s-yes.png" % asked
	var sheet := Sheet.build(_content, "message",
			Vector2(DESIGN.x / 2.0, maxf(_mid(314), below + 2.0)), parts, icon, true)
	var top := sheet.position.y + sheet.size.y + 8.0
	var shown: Array = _shown["cards"]
	if shown.size() == 1:
		_draw_large_card(shown[0], Rect2(85, top, 220, 308))
	else:
		for i in shown.size():
			_draw_large_card(shown[i], Rect2(18 + i * 182, top + 24, 172, 240))


func _draw_large_card(card_id: String, rect: Rect2) -> void:
	var path: String = catalog.cards[card_id]["image"]
	var card := Kit.image(_content,
			path.trim_prefix("images/").replace("cards/", "cards/large/"), rect)
	card.material = Card.corners()
	_large.append(card)


func _draw_alert(theft: Dictionary) -> void:
	_dim()
	var detail := Kit.text("steal_detail",
			{"n": theft["thief_slot"] + 1, "m": theft["target_slot"] + 1})
	detail = detail.replace("Sa 1e ", "Sa 1re ").replace("ta 1e.", "ta 1re.")
	var can_block: bool = view["players"][view["me"]]["hand"]["antitheft"] > 0
	var block := _send.bind({"type": "answer_steal", "choice": "antitheft"})

	var sock := TextureRect.new()
	sock.texture = Kit.texture("socks/steal.png")
	sock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sock.size = Vector2(96, 100)

	var card := TextureRect.new()
	card.texture = Kit.texture("cards/antitheft.webp")
	card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card.size = Vector2(90, 126)
	card.material = Card.corners(true)
	if can_block:
		card.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed:
				block.call_deferred())
	else:
		card.modulate.a = 0.3

	_countdown = TextureProgressBar.new()
	_countdown.texture_under = Kit.texture("interface/timer.png")
	_countdown.texture_progress = Kit.texture("interface/timer-full.png")
	_countdown.max_value = 1.0
	_countdown.step = 0.0
	_countdown.scale = Vector2.ONE * 0.2
	_countdown.value = theft_seconds_left() / Kit.seconds("antitheft_reaction")

	Sheet.build(_content, "dialog", Vector2(DESIGN.x / 2.0, _mid(422)), [
		{"node": sock, "size": sock.size},
		{"text": Kit.text("steal_alert",
				{"player": referee.seats()[theft["thief"]]["name"]}), "role": "title"},
		{"text": _hint() if _guided() else detail, "role": "text"},
		{"node": card, "size": card.size},
		{"button": "antitheft", "label": "Antivol !", "press": block,
				"primary": true, "enabled": can_block},
		{"button": "allow", "label": "Laisser faire",
				"press": _send.bind({"type": "answer_steal", "choice": "allow"})},
	] + ([] if _guided() else [{"node": _countdown, "size": Vector2(224, 28)}]))
	if _guided():
		_countdown.free()
		_countdown = null


## End screen: banner, the winning pairs face up, then replay or leave.
func _draw_end() -> void:
	var paper := TextureRect.new()
	paper.texture = Kit.texture("backgrounds/paper-yellow.png")
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.stretch_mode = TextureRect.STRETCH_TILE
	paper.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	paper.position = -_content.position
	paper.size = size * 4.0
	paper.scale = Vector2.ONE * 0.25
	_content.add_child(paper)
	var me: int = view["me"]
	var winners: Array = view["winners"]
	var banner := "lost"
	var value := ""
	var shown := int(winners[0])
	if me in winners:
		banner = "won" if winners.size() == 1 else "draw"
		value = Kit.text("won")
		shown = me
	else:
		value = Kit.text("lost", {"player": referee.seats()[shown]["name"]})
	if view["blocked"]:
		value = Kit.text("deadlock")
	if _guided():
		value = Kit.text("tutorial_end")
	_large.append(Kit.image(_content, "interface/banner-%s.png" % banner,
			Rect2(25, _mid(70), 340, 92)))
	Kit.label(_content, value, Rect2(30, _mid(180), 330, 60),
			Sheet.size_of("text"))
	var pairs: Array = view["players"][shown]["pairs"]
	for i in pairs.size():
		for j in 2:
			var path: String = catalog.cards[pairs[i][j]]["image"]
			var card := Kit.image(_content, path.trim_prefix("images/"),
					Rect2(89 + j * 100, _mid(250) + i * 170, 112, 156))
			card.material = Card.corners()
			card.pivot_offset = card.size / 2.0
			card.rotation = [-0.07, 0.06, -0.04, 0.09][i * 2 + j]
			_large.append(card)
	# Online, only the creator of the game starts another one.
	if referee.pausable or referee.host:
		Kit.soft_button(_content, "replay", Rect2(65, _mid(625), 260, 74), Kit.text("replay"), "",
				func() -> void: referee.start(), true, Kit.color("primary"))
	else:
		Kit.label(_content, Kit.text("waiting_host"), Rect2(40, _mid(625), 310, 74),
				Sheet.size_of("text"))
	Kit.soft_button(_content, "quit", Rect2(65, _mid(710), 260, 70), Kit.text("quit"), "",
			go.emit.bind("home"))


func _draw_quit() -> void:
	_dim()
	Sheet.build(_content, "dialog", Vector2(DESIGN.x / 2.0, _mid(422)), [
		{"text": Kit.text("quit_question"), "role": "title"},
		{"text": Kit.text("quit_paused" if referee.pausable else "quit_running"),
				"role": "text"},
		{"button": "keep_playing", "label": Kit.text("keep_playing"), "primary": true,
				"press": func() -> void:
					_quit_asked = false
					_redraw()},
		{"button": "quit", "label": Kit.text("quit"), "press": go.emit.bind("home")},
	])
