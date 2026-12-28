extends RefCounted

# Soft-edged HUD pieces: rounded cards, bars, shadows that fade out, and root borders.

const RootArt := preload("res://scripts/root_art.gd")
const SHADOW := Color("#060b0b")

static var _boxes := {}


# A card with uneven round corners and a soft shadow. unit is one screen pixel.
# Kept between calls, so callers must not change the box they get.
static func box(fill: Color, border: Color, width := 2.0, unit := 1.0, shadow := 6.0) -> StyleBoxFlat:
	var key := hash([fill, border, width, unit, shadow])
	if _boxes.has(key):
		return _boxes[key]
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.border_blend = false
	style.set_border_width_all(maxi(1, roundi(width * unit)))
	# A heavier lower edge makes the card look cut from wood.
	style.border_width_bottom = maxi(1, roundi((width + 1.5) * unit))
	var small := roundi(7.0 * unit)
	var large := roundi(12.0 * unit)
	style.corner_radius_top_left = small
	style.corner_radius_top_right = large
	style.corner_radius_bottom_right = small
	style.corner_radius_bottom_left = large
	style.corner_detail = 6
	style.shadow_color = Color(SHADOW, 0.4 * fill.a)
	style.shadow_size = roundi(shadow * unit)
	# Hover and pulse colours are few, but never let the store grow without limit.
	if _boxes.size() > 200:
		_boxes.clear()
	_boxes[key] = style
	return style


static func card(
	canvas: CanvasItem, rect: Rect2, fill: Color, border: Color,
	width := 2.0, unit := 1.0, shadow := 6.0
) -> void:
	canvas.draw_style_box(box(fill, border, width, unit, shadow), rect)


# A rounded bar with a bright upper edge. ratio is 0 to 1.
static func meter(canvas: CanvasItem, rect: Rect2, ratio: float, back: Color, fill: Color, unit := 1.0) -> void:
	canvas.draw_style_box(_pill(back, rect.size.y * 0.42), rect)
	var filled := Rect2(rect.position, Vector2(rect.size.x * clampf(ratio, 0.0, 1.0), rect.size.y))
	if filled.size.x < 2.0 * unit:
		return
	canvas.draw_style_box(_pill(fill, rect.size.y * 0.42), filled)
	if filled.size.x > rect.size.y:
		var shine := Rect2(filled.position + Vector2(rect.size.y * 0.35, 2.5 * unit), Vector2(filled.size.x - rect.size.y * 0.7, 3.5 * unit))
		canvas.draw_style_box(_pill(fill.lightened(0.35), 1.7 * unit), shine)


static func _pill(fill: Color, radius: float) -> StyleBoxFlat:
	var key := hash([fill, radius])
	if not _boxes.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.set_corner_radius_all(maxi(1, roundi(radius)))
		_boxes[key] = style
	return _boxes[key]


# Darkness that starts at nothing and grows to color along a line, over reach pixels.
# from and to are the solid side. The far side wanders, so no straight edge shows.
static func fade(canvas: CanvasItem, from: Vector2, to: Vector2, reach: Vector2, color: Color, seed_value: int) -> void:
	var pieces := maxi(2, int(from.distance_to(to) / 26.0))
	var near := PackedVector2Array()
	var middle := PackedVector2Array()
	var far := PackedVector2Array()
	for index in range(pieces + 1):
		var place := from.lerp(to, float(index) / pieces)
		var wander := 1.0 + 0.3 * RootArt.noise(seed_value, index)
		near.append(place)
		middle.append(place + reach * 0.4 * wander)
		far.append(place + reach * wander)
	RootArt.strip(canvas, near, middle, color, Color(color, color.a * 0.45))
	RootArt.strip(canvas, middle, far, Color(color, color.a * 0.45), Color(color, 0.0))


# Two roots twisted round each other, from one point to another, with offshoots.
static func twine(canvas: CanvasItem, from: Vector2, to: Vector2, thickness: float, seed_value: int) -> void:
	var length := from.distance_to(to)
	var side := (to - from).orthogonal().normalized()
	var pieces := maxi(4, int(length / 9.0))
	var strands: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]
	for index in range(pieces + 1):
		var along := float(index) / pieces
		var twist := along * length * 0.034 + 0.5 * RootArt.noise(seed_value, floori(index / 5.0))
		var drift := 2.6 * sin(along * length * 0.011 + seed_value) + 0.9 * RootArt.noise(seed_value + 5, index)
		for strand in range(2):
			var swing := sin(twist + PI * strand) * thickness * 0.62
			strands[strand].append(from.lerp(to, along) + side * (swing + drift))
	for index in range(3, pieces - 2, 5):
		var key := seed_value + index * 13
		var facing := 1.0 if index % 2 == 0 else -1.0
		RootArt.rootlet(
			canvas, strands[0][index], (side * facing).rotated(RootArt.noise(key, 2) * 0.8),
			13.0 + 5.0 * RootArt.noise(key, 3), key, RootArt.BARK, index % 10 == 3
		)
	RootArt.limb(canvas, strands[1], thickness * 0.55, thickness * 0.55, RootArt.BARK_LIGHT.darkened(0.12), 1.5)
	RootArt.limb(canvas, strands[0], thickness, thickness * 0.85, RootArt.BARK, 1.5)
	# The thin strand comes back over the top on every other turn.
	var piece := PackedVector2Array()
	for index in range(pieces + 1):
		var turn := _is_over(index, pieces, length)
		if turn:
			piece.append(strands[1][index])
		if (not turn or index == pieces) and piece.size() > 0:
			RootArt.limb(canvas, piece, thickness * 0.55, thickness * 0.55, RootArt.BARK_LIGHT.darkened(0.12), 1.5)
			piece = PackedVector2Array()


static func _is_over(index: int, pieces: int, length: float) -> bool:
	return cos(float(index) / pieces * length * 0.034) > 0.0
