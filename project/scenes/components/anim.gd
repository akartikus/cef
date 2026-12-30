extends RefCounted
## Small movements of the images of the kit. A tween belongs to its node: rebuilding
## a screen ends it, and the screen then shows the final state.
## When the phone asks for less motion, every movement becomes a fade.

const Kit := preload("res://scenes/components/kit.gd")
const Settings := preload("res://scenes/components/settings.gd")
const FADE := 0.2


static func reduced() -> bool:
	return Settings.read("less_motion") \
			or DisplayServer.accessibility_should_reduce_animation() == 1


static func fade(node: CanvasItem, delay: float = 0.0, duration: float = FADE) -> Tween:
	var alpha := node.modulate.a
	node.modulate.a = 0.0
	var tween := node.create_tween()
	tween.tween_property(node, "modulate:a", alpha, duration).set_delay(delay)
	return tween


## Grows from small to its size, with a little bounce.
static func pop(node: Control, duration: float, delay: float = 0.0) -> void:
	if reduced():
		fade(node, delay)
		return
	var full := node.scale
	node.pivot_offset = node.size / 2.0
	node.scale = full * 0.2
	var tween := node.create_tween()
	if delay > 0.0:
		node.modulate.a = 0.0
		tween.tween_interval(delay)
		tween.tween_property(node, "modulate:a", 1.0, 0.01)
	tween.tween_property(node, "scale", full, duration) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Slides to its place from another point.
static func slide(node: Control, from: Vector2, duration: float, delay: float = 0.0,
		bounce: bool = true) -> void:
	if reduced():
		fade(node, delay)
		return
	var to := node.position
	node.position = from
	var tween := node.create_tween()
	if delay > 0.0:
		node.modulate.a = 0.0
		tween.tween_interval(delay)
		tween.tween_property(node, "modulate:a", 1.0, 0.01)
	tween.tween_property(node, "position", to, duration) \
			.set_trans(Tween.TRANS_BACK if bounce else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


static func shake(node: Control, duration: float, delay: float = 0.0) -> void:
	if reduced():
		return
	var x := node.position.x
	var tween := node.create_tween()
	tween.tween_interval(delay)
	for offset: float in [6.0, -6.0, 5.0, -4.0, 2.0, 0.0]:
		tween.tween_property(node, "position:x", x + offset, duration / 6.0)


static func hop(node: Control, duration: float, height: float = 12.0) -> void:
	if reduced():
		return
	var y := node.position.y
	var tween := node.create_tween()
	tween.tween_property(node, "position:y", y - height, duration / 2.0).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "position:y", y, duration / 2.0).set_ease(Tween.EASE_IN)


## Turns a card over: it shows "before" first, then what the card holds.
static func flip(card: Control, before: String, duration: float, delay: float = 0.0) -> void:
	if reduced():
		fade(card, delay)
		return
	var cover := Kit.image(card, before, Rect2(Vector2.ZERO, card.size))
	cover.material = preload("res://scenes/components/card.gd").corners(true)
	card.pivot_offset = card.size / 2.0
	var tween := card.create_tween()
	tween.tween_interval(delay)
	tween.tween_property(card, "scale:x", 0.0, duration / 2.0)
	tween.tween_callback(cover.hide)
	tween.tween_property(card, "scale:x", 1.0, duration / 2.0)


## A card seen by its owner only: grows, turns over, stays, turns back and leaves.
static func peek(card: Control, back: String, turn: float, look: float) -> void:
	var cover := Kit.image(card, back, Rect2(Vector2.ZERO, card.size))
	cover.material = preload("res://scenes/components/card.gd").corners(true)
	card.pivot_offset = card.size / 2.0
	if reduced():
		cover.hide()
		fade(card)
		return
	card.scale = Vector2.ONE * 0.25
	var tween := card.create_tween()
	tween.tween_property(card, "scale", Vector2.ONE, turn / 2.0)
	tween.tween_property(card, "scale:x", 0.0, turn / 4.0)
	tween.tween_callback(cover.hide)
	tween.tween_property(card, "scale:x", 1.0, turn / 4.0)
	tween.tween_interval(look)
	tween.tween_property(card, "scale:x", 0.0, turn / 4.0)
	tween.tween_callback(cover.show)
	tween.tween_property(card, "scale:x", 1.0, turn / 4.0)
	tween.tween_property(card, "scale", Vector2.ONE * 0.25, turn / 2.0)


## Swings slowly from side to side, forever.
static func sway(node: Control, period: float, angle: float = 0.07) -> void:
	if reduced():
		return
	node.pivot_offset = Vector2(node.size.x / 2.0, 0.0)
	node.rotation = -angle
	var tween := node.create_tween().set_loops()
	tween.tween_property(node, "rotation", angle, period / 2.0).set_trans(Tween.TRANS_SINE)
	tween.tween_property(node, "rotation", -angle, period / 2.0).set_trans(Tween.TRANS_SINE)
