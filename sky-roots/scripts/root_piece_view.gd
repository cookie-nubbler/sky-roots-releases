extends Node2D

# One placed root. It sits in map space, so panning and zooming move it without a redraw.

const RootArt := preload("res://scripts/root_art.gd")
const RootPartWoody := preload("res://scripts/root_part_woody.gd")
const RootPartSpecial := preload("res://scripts/root_part_special.gd")
const RootPartFamily := preload("res://scripts/root_part_family.gd")
const RootPartWild := preload("res://scripts/root_part_wild.gd")
const RootFamilyTrim := preload("res://scripts/root_family_trim.gd")
const SPECIAL_PARTS := ["nodule", "graft", "mycelium", "thorn", "sponge", "tuber", "sleeper"]
const FAMILY_PARTS := ["briar", "crescent", "icicle", "puffball"]
const WILD_PARTS := ["tide", "sundew", "snapjaw", "pitcher", "bladder", "runner", "clock", "stray", "chimera"]
# These have their own threads, holes or sparks, so leafy rootlets would clutter them.
const LEAFLESS_PARTS := [
	"briar", "creeper", "crescent", "icicle", "lightning", "mycelium", "nodule", "sponge", "thorn", "weeper",
	"tide", "sundew", "snapjaw", "pitcher", "bladder", "runner", "clock", "stray", "chimera"
]

var part_id := ""
var family := ""
var color := Color.WHITE
var body: Array = []
var seed_value := 0
# Its family's colour while the family gives a gift, otherwise transparent.
var glow := Color.TRANSPARENT


# Pieces are reused by position in the list, so this redraws only when the part changes.
func show_section(section: Dictionary, definition: Dictionary, next_glow := Color.TRANSPARENT) -> void:
	transform = section_transform(section)
	var next_seed := section_seed(section)
	if part_id == section["part_id"] and seed_value == next_seed and glow == next_glow:
		return
	part_id = section["part_id"]
	color = definition["color"]
	family = definition.get("family", "")
	body = definition["body"]
	seed_value = next_seed
	glow = next_glow
	queue_redraw()


func _draw() -> void:
	if part_id.is_empty():
		return
	if glow.a > 0.0:
		for spread: float in [11.0, 7.0, 3.5]:
			for shape in Geometry2D.offset_polygon(PackedVector2Array(body), spread, Geometry2D.JOIN_ROUND):
				draw_colored_polygon(shape, Color(glow, 0.13))
	draw_part(self, part_id, family, body, Transform2D.IDENTITY, color, seed_value)


static func section_transform(section: Dictionary) -> Transform2D:
	var placed := Transform2D(section["rotation"], section["position"])
	return placed * Transform2D.FLIP_Y if section.get("flip", false) else placed


static func section_seed(section: Dictionary) -> int:
	return (hash(Vector2i(section["position"])) + hash(section["part_id"])) % 100000


# Leaves the canvas with no transform set.
static func draw_part(
	canvas: CanvasItem, part: String, family_id: String, outline: Array, to_canvas: Transform2D,
	tint: Color, seed_number: int
) -> void:
	var time := Time.get_ticks_msec() * 0.001
	canvas.draw_set_transform_matrix(to_canvas)
	if not part in LEAFLESS_PARTS:
		# Family growths take the place of the leaves.
		_draw_rootlets(canvas, PackedVector2Array(outline), seed_number, tint, not RootFamilyTrim.SPOTS.has(part))
	RootFamilyTrim.behind(canvas, part, family_id, tint, seed_number, time)
	var art: GDScript = RootPartWoody
	if part in FAMILY_PARTS:
		art = RootPartFamily
	elif part in WILD_PARTS:
		art = RootPartWild
	elif part in SPECIAL_PARTS:
		art = RootPartSpecial
	art.draw(canvas, part, to_canvas, tint, seed_number, time)
	canvas.draw_set_transform_matrix(to_canvas)
	RootFamilyTrim.front(canvas, part, family_id, tint, seed_number)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


# Draws a part fitted and centred in area, with a slight outline margin.
# Leaves the canvas with no transform set.
static func draw_icon(canvas: CanvasItem, part: String, family_id: String, outline: Array, tint: Color, area: Rect2) -> void:
	var bounds := Rect2(outline[0], Vector2.ZERO)
	for point in outline:
		bounds = bounds.expand(point)
	# Family growths reach further out than the body.
	bounds = bounds.grow(17.0 if RootFamilyTrim.SPOTS.has(part) else 6.0)
	var fit := minf(area.size.x / bounds.size.x, area.size.y / bounds.size.y)
	var to_icon := Transform2D(0.0, Vector2.ONE * fit, 0.0, area.get_center() - bounds.get_center() * fit)
	draw_part(canvas, part, family_id, outline, to_icon, tint, 11)
	canvas.draw_set_transform(Vector2.ZERO)


# Hairs and sprouts grow out from under the body. They are decoration only.
static func _draw_rootlets(canvas: CanvasItem, outline: PackedVector2Array, seed_number: int, tint: Color, leafy: bool) -> void:
	var travelled := 16.0
	var count := 0
	for index in range(outline.size()):
		var from := outline[index]
		var to := outline[(index + 1) % outline.size()]
		var length := from.distance_to(to)
		var outward := (to - from).orthogonal().normalized()
		if Geometry2D.is_point_in_polygon(from.lerp(to, 0.5) + outward * 2.0, outline):
			outward = -outward
		while travelled < length:
			var key := seed_number + count * 37
			RootArt.rootlet(
				canvas, from.lerp(to, travelled / length), outward.rotated(RootArt.noise(key, 9) * 0.7),
				12.0 + RootArt.noise(key, 8) * 5.0, key, tint.darkened(0.2), leafy and count % 2 == 0
			)
			travelled += 32.0 + RootArt.noise(key, 7) * 9.0
			count += 1
		travelled -= length
