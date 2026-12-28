extends RefCounted

# Four family root pieces: briar, crescent, icicle and puffball.
# Each is recognisable by silhouette before colour. Only RootArt.noise adds variety.

const RootArt := preload("res://scripts/root_art.gd")
const RootPartSpecial := preload("res://scripts/root_part_special.gd")
const CANE := Color(0.38, 0.17, 0.13)
const THORN_PALE := Color(0.92, 0.84, 0.8)
const PETAL := Color(0.98, 0.55, 0.68)
const ROSE_CENTRE := Color(0.98, 0.84, 0.3)
static var BRIAR_THORN_X := PackedFloat32Array([12.0, 26.0, 40.0, 56.0, 70.0, 84.0, 98.0])


static func draw(
	canvas: CanvasItem, part_id: String, to_canvas: Transform2D,
	color: Color, seed_value: int, time: float
) -> void:
	canvas.draw_set_transform_matrix(to_canvas)
	match part_id:
		"briar":
			_briar(canvas, color, seed_value)
		"crescent":
			_crescent(canvas, color, seed_value, time)
		"icicle":
			_icicle(canvas, color, seed_value, time)
		"puffball":
			_puffball(canvas, color, seed_value, time)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


# Briar: a dark red-brown cane that waves, with hooked thorns and one wild rose.
static func _briar(canvas: CanvasItem, color: Color, seed_value: int) -> void:
	var alpha := color.a
	var dark := Color(RootArt.BARK_DARK, alpha)
	var cane := Color(CANE, alpha)
	var stem := PackedVector2Array()
	for index in range(29):
		var along := index / 28.0
		stem.append(Vector2(112.0 * along, sin(along * TAU * 1.5 + seed_value % 7) * 2.2 * sin(along * PI)))
	RootArt.limb(canvas, stem, 8.0, 4.5, cane, 1.5)
	for index in range(BRIAR_THORN_X.size()):
		var at_x := BRIAR_THORN_X[index]
		var side := -1.0 if index % 2 == 0 else 1.0
		var base := Vector2(at_x, side * 3.0)
		var hook := RootArt.curve(base, Vector2(at_x + 1.0, side * 9.0), Vector2(at_x + 7.0, side * 15.0), 6)
		var widths := PackedFloat32Array()
		var outer := PackedFloat32Array()
		for step in range(hook.size()):
			var width := lerpf(4.2, 0.9, float(step) / (hook.size() - 1))
			widths.append(width)
			outer.append(width + 2.2)
		RootArt.ribbon(canvas, hook, outer, dark, dark)
		RootArt.ribbon(canvas, hook, widths, Color(cane.lightened(0.3), alpha), Color(cane.lightened(0.1), alpha))
		RootArt.ribbon(canvas, hook.slice(4), widths.slice(4), Color(THORN_PALE, alpha), Color(THORN_PALE.darkened(0.12), alpha))
	var rose := Vector2(50.0, -8.0)
	for petal in range(5):
		var at := rose + Vector2.RIGHT.rotated(TAU * petal / 5.0 + 0.2) * 3.6
		canvas.draw_circle(at, 3.4, Color(PETAL.darkened(0.2), alpha))
		canvas.draw_circle(at, 2.8, Color(PETAL, alpha))
	canvas.draw_circle(rose, 2.0, Color(ROSE_CENTRE, alpha))
	RootPartSpecial._collar(canvas, Color(cane.lightened(0.1), alpha), dark, seed_value)


# Crescent: a pale-gold moon band with craters and a slow glow.
static func _crescent(canvas: CanvasItem, color: Color, seed_value: int, time: float) -> void:
	var alpha := color.a
	var ink := Color(RootArt.BARK_DARK, alpha)
	var glow := Color(1.0, 0.93, 0.66, alpha * (0.035 + 0.015 * sin(time * 1.3)))
	for ring in range(7):
		canvas.draw_circle(Vector2(52.0, 2.0), 40.0 - ring * 4.0, glow)
	var upper := RootArt.curve(Vector2(0.0, -4.0), Vector2(64.0, 12.0), Vector2(100.0, -30.0), 16)
	var lower := RootArt.curve(Vector2(0.0, 5.0), Vector2(74.0, 44.0), Vector2(100.0, -30.0), 16)
	RootArt.strip(canvas, upper, lower, Color(0.99, 0.94, 0.74, alpha), Color(0.8, 0.62, 0.28, alpha))
	var outline := upper.duplicate()
	var back := lower.duplicate()
	back.reverse()
	outline.append_array(back)
	outline.append(upper[0])
	canvas.draw_polyline(outline, ink, 2.0, true)
	var craters := [
		[Vector2(26.0, 7.5), 2.0], [Vector2(46.0, 11.0), 3.0],
		[Vector2(63.0, 8.0), 1.8], [Vector2(79.0, -1.0), 2.2],
	]
	for crater in craters:
		canvas.draw_circle(crater[0], crater[1] + 0.6, Color(0.62, 0.46, 0.2, alpha))
		canvas.draw_circle(crater[0] + Vector2(0.3, 0.5), crater[1], Color(0.84, 0.68, 0.36, alpha))
	RootPartSpecial._collar(canvas, Color(0.9, 0.8, 0.5, alpha), ink, seed_value)


# Icicle: a jagged blue spike with side points, facet lines and twinkling glints.
static func _icicle(canvas: CanvasItem, color: Color, seed_value: int, time: float) -> void:
	var alpha := color.a
	var ink := Color(0.13, 0.27, 0.42, alpha)
	var light := Color(0.86, 0.96, 1.0, alpha)
	var middle := Color(0.6, 0.84, 0.97, alpha)
	var deep := Color(0.38, 0.66, 0.88, alpha)
	# Each side point leans toward the tip and grows out of the spike.
	var points: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(26.0, -5.0), Vector2(56.0, -19.0), Vector2(50.0, -4.0)]),
		PackedVector2Array([Vector2(44.0, 4.0), Vector2(76.0, 18.0), Vector2(68.0, 3.0)]),
		PackedVector2Array([Vector2(74.0, -3.0), Vector2(98.0, -12.0), Vector2(90.0, -2.0)]),
	]
	for point in points:
		canvas.draw_colored_polygon(point, middle if point[1].y < 0.0 else deep)
		canvas.draw_polyline(PackedVector2Array([point[0], point[1], point[2]]), ink, 2.0, true)
	var upper := PackedVector2Array([Vector2(0.0, -9.0), Vector2(30.0, -8.0), Vector2(52.0, -6.0), Vector2(90.0, -4.5), Vector2(140.0, 0.0)])
	var ridge := PackedVector2Array([Vector2(0.0, -2.0), Vector2(30.0, -1.0), Vector2(52.0, 0.5), Vector2(90.0, 0.0), Vector2(140.0, 0.0)])
	var lower := PackedVector2Array([Vector2(0.0, 9.0), Vector2(30.0, 8.0), Vector2(52.0, 6.5), Vector2(90.0, 4.0), Vector2(140.0, 0.0)])
	RootArt.strip(canvas, upper, ridge, light, middle)
	RootArt.strip(canvas, ridge, lower, middle, deep)
	canvas.draw_polyline(ridge, Color(1.0, 1.0, 1.0, alpha * 0.8), 1.0, true)
	canvas.draw_polyline(upper, ink, 2.0, true)
	canvas.draw_polyline(lower, ink, 2.0, true)
	var glints := [Vector2(20.0, -5.0), Vector2(66.0, -3.0), Vector2(104.0, -1.0)]
	for index in range(glints.size()):
		var at: Vector2 = glints[index]
		var strength := 0.55 + 0.45 * sin(time * 3.0 + index * 2.1)
		var reach := 3.6 * strength
		var glint := Color(1.0, 1.0, 1.0, alpha * strength)
		canvas.draw_line(at - Vector2(reach, 0.0), at + Vector2(reach, 0.0), glint, 1.0, true)
		canvas.draw_line(at - Vector2(0.0, reach), at + Vector2(0.0, reach), glint, 1.0, true)
	RootPartSpecial._collar(canvas, middle, ink, seed_value)


# Puffball: a thin stalk through a round violet cap with spots and drifting spores.
static func _puffball(canvas: CanvasItem, color: Color, seed_value: int, time: float) -> void:
	var alpha := color.a
	var dark := Color(RootArt.BARK_DARK, alpha)
	var cap_centre := Vector2(44.0, -2.0)
	var stalk := Color(color.lerp(RootArt.BARK_LIGHT, 0.45), alpha)
	RootArt.limb(canvas, PackedVector2Array([Vector2(0.0, 0.0), Vector2(44.0, 0.0), Vector2(88.0, 0.0)]), 4.0, 3.0, stalk, 1.2)
	canvas.draw_circle(cap_centre, 19.6, dark)
	canvas.draw_circle(cap_centre, 18.6, Color(color.darkened(0.35), alpha))
	canvas.draw_circle(cap_centre + Vector2(0.0, -1.2), 17.0, Color(color, alpha))
	canvas.draw_circle(cap_centre + Vector2(0.0, -3.0), 13.0, Color(color.lightened(0.22), alpha))
	for index in range(6):
		var angle := TAU * index / 6.0 + 0.5 + RootArt.noise(seed_value, index) * 0.2
		var at := cap_centre + Vector2.RIGHT.rotated(angle) * 10.0
		canvas.draw_circle(at, 1.9 + 0.5 * absf(RootArt.noise(seed_value, index + 6)), Color(0.95, 0.9, 1.0, alpha * 0.9))
	for index in range(4):
		var phase := fposmod(time * 0.4 + index * 0.25, 1.0)
		var at := Vector2(44.0 + (index - 1.5) * 9.0 + sin(time * 1.3 + index) * 1.5, 4.0 - 20.0 * phase)
		canvas.draw_circle(at, 1.1, Color(0.96, 0.9, 1.0, alpha * (1.0 - phase) * 0.9))
	RootPartSpecial._collar(canvas, Color(RootArt.BARK, alpha).lerp(color, 0.3), dark, seed_value)
