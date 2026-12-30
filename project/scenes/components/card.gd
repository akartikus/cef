extends BaseButton
## One sock place of a line: the card (or its back), its markers and its outline.
## It only draws what the view holds: a hidden sock has no identity here.

const Kit := preload("res://scenes/components/kit.gd")
const Cards := preload("res://rules/cards.gd")
const ROUNDED := preload("res://scenes/components/rounded_corners.gdshader")

static var _materials: Dictionary = {}


## edged: a light white edge, for the sock cards lying on the table.
static func corners(edged: bool = false) -> ShaderMaterial:
	if not _materials.has(edged):
		var material := ShaderMaterial.new()
		material.shader = ROUNDED
		material.set_shader_parameter("radius", Kit.style["card"]["corner_radius_width_ratio"])
		if edged:
			material.set_shader_parameter("border", Kit.style["card"]["back_border_width_ratio"])
		_materials[edged] = material
	return _materials[edged]


## slot is null (empty place) or {"card": String, "markers": Array}.
func setup(catalog: Cards, slot: Variant, rect: Rect2, marker_size: float,
		outlined: bool) -> void:
	position = rect.position
	size = rect.size
	focus_mode = Control.FOCUS_NONE
	if slot == null:
		disabled = true
		Kit.image(self, "interface/empty-slot.png", Rect2(Vector2.ZERO, size))
		return
	var hidden: bool = slot["card"] == "hidden"
	var path: String = "cards/back-sock.webp" if hidden \
			else str(catalog.cards[slot["card"]]["image"]).trim_prefix("images/")
	var face := Kit.image(self, path, Rect2(Vector2.ZERO, size))
	face.material = corners(true)
	accessibility_name = "Chaussette cachée" if hidden else str(catalog.cards[slot["card"]]["name"])
	if outlined:
		# The outline image has a margin of 70 px around a 1260 x 1760 card.
		var unit := size.x / 1260.0
		Kit.image(self, "interface/selection-outline.png",
				Rect2(Vector2(-70, -70) * unit, Vector2(1400, 1900) * unit))
	_add_markers(catalog, slot["markers"], marker_size)


## Each family is shown once: a repeated question gives the same answer.
func _add_markers(catalog: Cards, markers: Array, marker_size: float) -> void:
	var shown: Dictionary = {}
	for marker: Dictionary in markers:
		shown[marker["family"]] = marker["yes"]
	var list: Array = shown.keys()
	for i in list.size():
		var row: int = i / 2
		var in_row := mini(2, list.size() - row * 2)
		var left := (size.x - in_row * (marker_size + 1.0)) / 2.0 + (i % 2) * (marker_size + 1.0)
		var top := size.y - marker_size * 0.6 - row * (marker_size - 2.0)
		var path := "markers/%s-%s.png" % [list[i], "yes" if shown[list[i]] else "no"]
		var marker := Kit.image(self, path, Rect2(left, top, marker_size, marker_size))
		marker.name = "marker_%s" % list[i]
