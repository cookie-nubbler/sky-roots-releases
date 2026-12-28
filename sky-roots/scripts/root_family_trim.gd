extends RefCounted

# Growths and a family crest that make the root pieces read as four families.
# Growths go behind the root so their bases hide under the wood; marks and the crest go in front.

const RootArt := preload("res://scripts/root_art.gd")

# Part ids to spots: x, y and the angle a growth points, in the root's own space.
const SPOTS := {
	"fork": [Vector3(26.0, -4.0, -1.2), Vector3(66.0, -19.0, -2.1), Vector3(102.0, -40.0, 1.2), Vector3(66.0, 19.0, 2.1), Vector3(98.0, 48.0, 1.6)],
	"creeper": [Vector3(30.0, -10.0, -1.2), Vector3(45.0, -5.0, -1.0), Vector3(75.0, -1.0, 1.2), Vector3(60.0, 4.0, 1.3), Vector3(105.0, -4.0, -0.9)],
	"graft": [Vector3(20.0, -3.0, -1.2), Vector3(50.0, 2.5, 1.1), Vector3(70.0, 2.0, 1.4), Vector3(86.0, -5.0, -1.0), Vector3(96.0, 3.0, 0.9)],
	"thorn": [Vector3(18.0, -3.0, -1.3), Vector3(33.0, -9.0, -1.1), Vector3(50.0, -2.0, -1.0), Vector3(73.0, -7.0, -1.0), Vector3(45.0, 2.5, 1.2), Vector3(68.0, 9.0, 1.3)],
	"bulb": [Vector3(30.0, -3.0, -1.3), Vector3(62.0, -4.0, -1.1), Vector3(90.0, -9.0, -1.2), Vector3(60.0, 3.0, 1.3), Vector3(122.0, 4.5, 0.8)],
	"nodule": [Vector3(20.0, -2.0, -1.4), Vector3(30.0, -11.0, -1.2), Vector3(38.0, 10.0, 1.3)],
	"tuber": [Vector3(30.0, -10.0, -1.2), Vector3(50.0, -16.0, -1.1), Vector3(72.0, -13.0, -0.9), Vector3(45.0, 14.0, 1.3), Vector3(70.0, 14.0, 1.1)],
	"bend": [Vector3(20.0, -4.0, -1.4), Vector3(65.0, -24.0, -1.0), Vector3(78.0, -30.0, 0.6), Vector3(88.0, -48.0, -0.9)],
	"taproot": [Vector3(20.0, -5.5, -1.3), Vector3(60.0, -4.0, -1.1), Vector3(100.0, -2.5, -1.0), Vector3(40.0, 4.5, 1.2), Vector3(85.0, 3.0, 1.1)],
	"sleeper": [Vector3(25.0, -2.0, -1.3), Vector3(60.0, -8.0, -1.0), Vector3(35.0, 2.0, 1.3), Vector3(68.0, 8.0, 1.2)],
	"weeper": [Vector3(40.0, -3.0, -1.2), Vector3(60.0, 5.0, 1.3), Vector3(85.0, 8.0, 0.9), Vector3(100.0, 6.0, 0.8)],
	"feeder": [Vector3(25.0, -5.0, -1.3), Vector3(50.0, -3.7, -1.0), Vector3(40.0, 4.0, 1.3), Vector3(80.0, 1.0, 0.9)],
	"lightning": [Vector3(15.0, -1.0, -1.3), Vector3(25.0, 1.0, 1.3), Vector3(72.0, -15.0, -0.9), Vector3(110.0, -28.0, -1.2)],
	"mycelium": [Vector3(30.0, -0.5, -1.3), Vector3(60.0, 0.5, 1.2), Vector3(95.0, -0.5, -1.1), Vector3(125.0, 0.5, 1.3)],
	"sponge": [Vector3(28.0, -8.0, -1.3), Vector3(56.0, -10.0, -1.1), Vector3(36.0, 6.0, 1.2), Vector3(78.0, 6.0, 0.9), Vector3(72.0, -8.0, -0.8)],
}

const CREST := Vector2(17.0, 0.0)
const BACKING := Color("#1d120c")
const ROSE_BASE := Color("#7a2f3c")
const ROSE_TIP := Color("#ebd6cc")
const PETAL := Color("#fa8cad")
const CENTRE := Color("#fad64d")
const CREAM := Color("#fff3c4")
const SHADE := Color("#c9a857")
const ICE_LIGHT := Color("#e6f7ff")
const ICE_DARK := Color("#6db2e2")
const ICE_INK := Color("#173247")
const STEM := Color("#efe2f2")
const CAP := Color("#b07be0")
const CAP_LIGHT := Color("#d7b5f5")
const CAP_DOT := Color("#f6eefb")


static func behind(canvas: CanvasItem, part: String, family: String, color: Color, seed_value: int, time: float) -> void:
	if not SPOTS.has(part):
		return
	var spots: Array = SPOTS[part]
	var alpha := color.a
	var rose_index := posmod(seed_value, spots.size())
	for index in range(spots.size()):
		var spot: Vector3 = spots[index]
		var at := Vector2(spot.x, spot.y)
		var dir := Vector2.from_angle(spot.z)
		var small := RootArt.noise(seed_value, index + 17) > 0.0
		var length := _length(seed_value, index, small)
		match family:
			"bramble":
				if index == rose_index:
					_rose(canvas, at, dir, alpha)
				else:
					_thorn(canvas, at, dir, length, alpha)
			"moonseed":
				_moon(canvas, at, dir, length, alpha, seed_value + index, time)
			"hoarfrost":
				_shards(canvas, at, dir, length, alpha, seed_value + index)
			"fairy_ring":
				_toadstool(canvas, at, dir, length, alpha, seed_value + index, time)


static func front(canvas: CanvasItem, part: String, family: String, color: Color, seed_value: int) -> void:
	if not SPOTS.has(part):
		return
	var spots: Array = SPOTS[part]
	var alpha := color.a
	_crest(canvas, family, alpha)
	# Every second spot gets a quiet surface mark, nudged sideways so it sits on the wood.
	for index in range(0, spots.size(), 2):
		var spot: Vector3 = spots[index]
		var side := 1.0 if RootArt.noise(seed_value, index) > 0.0 else -1.0
		var mark := Vector2(spot.x + 4.0 * side, spot.y)
		match family:
			"bramble":
				_stub(canvas, mark, Vector2.from_angle(spot.z), alpha)
			"moonseed":
				_crater(canvas, mark, alpha)
			"hoarfrost":
				_rime(canvas, mark, alpha)
			"fairy_ring":
				_spores(canvas, mark, alpha)


static func _length(seed_value: int, index: int, small: bool) -> float:
	var base := 13.5 if small else 18.5
	return base * (1.0 + 0.18 * RootArt.noise(seed_value, index + 5))


static func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var out := points.duplicate()
	out.append(points[0])
	return out


# Rounded cap standing on base, facing along up.
static func _dome(base: Vector2, side: Vector2, up: Vector2, radius: float, height: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for step in range(9):
		var angle := PI * step / 8.0
		points.append(base + side * (-cos(angle) * radius) + up * (sin(angle) * height))
	return points


static func _ellipse(center: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for step in range(8):
		var angle := TAU * step / 8.0
		points.append(center + Vector2(cos(angle) * rx, sin(angle) * ry))
	return points


# Bramble: a hooked thorn that curls toward the root tip, dark rose at the base, pale at the point.
static func _thorn(canvas: CanvasItem, at: Vector2, dir: Vector2, length: float, alpha: float) -> void:
	var hook := RootArt.curve(at, at + dir * length * 0.8, at + dir * length * 0.72 + Vector2(length * 0.5, 0.0), 6)
	var widths := PackedFloat32Array()
	var outer := PackedFloat32Array()
	for step in range(hook.size()):
		var width := lerpf(length * 0.42, 0.6, float(step) / (hook.size() - 1))
		widths.append(width)
		outer.append(width + 3.0)
	var ink := Color(RootArt.BARK_DARK, alpha)
	RootArt.ribbon(canvas, hook, outer, ink, ink)
	RootArt.ribbon(canvas, hook, widths, Color(ROSE_BASE.lightened(0.18), alpha), Color(ROSE_BASE, alpha))
	RootArt.ribbon(canvas, hook.slice(3), widths.slice(3), Color(ROSE_TIP, alpha), Color(ROSE_TIP.darkened(0.18), alpha))


# Bramble: the one wild rose per root, on a short green stalk.
static func _rose(canvas: CanvasItem, at: Vector2, dir: Vector2, alpha: float) -> void:
	var centre := at + dir * 9.0
	var dark := Color(RootArt.BARK_DARK, alpha)
	canvas.draw_line(at, centre, dark, 3.0, true)
	for petal in range(5):
		canvas.draw_circle(centre + Vector2.RIGHT.rotated(TAU * petal / 5.0 + dir.angle()) * 3.6, 4.4, dark)
	for petal in range(5):
		canvas.draw_circle(centre + Vector2.RIGHT.rotated(TAU * petal / 5.0 + dir.angle()) * 3.6, 3.2, Color(PETAL.darkened(0.12 * (petal % 2)), alpha))
	canvas.draw_circle(centre, 2.3, Color(CENTRE, alpha))


# Moonseed: a curled pale stem with a moon seed hanging from it, gently swaying.
static func _moon(canvas: CanvasItem, at: Vector2, dir: Vector2, length: float, alpha: float, seed_value: int, time: float) -> void:
	var swing := dir.rotated(0.08 * sin(time * 0.9 + float(seed_value)))
	var tip := at + swing * length * 0.8 + Vector2(0.0, 1.0)
	var stem := RootArt.curve(at, at + swing * length * 0.8 + Vector2(-3.0, -2.0), tip, 6)
	RootArt.limb(canvas, stem, 2.4, 1.6, Color(0.91, 0.87, 0.72, alpha), 1.5)
	var radius := length * 0.29
	var moon := tip + (swing + Vector2(0.0, 0.4)).normalized() * radius * 0.8
	canvas.draw_circle(moon, radius + 4.0, Color(1.0, 0.95, 0.75, alpha * 0.07))
	canvas.draw_circle(moon, radius + 2.0, Color(1.0, 0.95, 0.75, alpha * 0.12))
	canvas.draw_circle(moon, radius + 1.0, Color(RootArt.BARK_DARK, alpha))
	canvas.draw_circle(moon, radius, Color(SHADE, alpha))
	canvas.draw_circle(moon - Vector2.ONE * radius * 0.16, radius * 0.8, Color(CREAM, alpha))
	canvas.draw_circle(moon + Vector2(-0.35, 0.2) * radius, radius * 0.24, Color(SHADE, alpha))


# Hoarfrost: a fan of pointed ice shards, light on one side and dark on the other.
static func _shards(canvas: CanvasItem, at: Vector2, dir: Vector2, length: float, alpha: float, seed_value: int) -> void:
	var ink := Color(ICE_INK, alpha)
	for shard: float in [-1.0, 1.0, 0.0]:
		var lean := shard * (0.5 + 0.12 * RootArt.noise(seed_value, int(shard) + 4))
		var out := dir.rotated(lean)
		var tip := at + out * length * (1.0 if shard == 0.0 else 0.66 + 0.12 * RootArt.noise(seed_value, int(shard) + 8))
		var side := out.orthogonal() * length * 0.15
		var belly := at + out * length * 0.3
		canvas.draw_polyline(PackedVector2Array([at, belly + side, tip, belly - side, at]), ink, 3.0)
		canvas.draw_colored_polygon(PackedVector2Array([at, belly + side, tip]), Color(ICE_LIGHT, alpha))
		canvas.draw_colored_polygon(PackedVector2Array([at, tip, belly - side]), Color(ICE_DARK, alpha))


# Fairy ring: a small toadstool standing out from the root, leaning slowly; some spots have a pair.
static func _toadstool(canvas: CanvasItem, at: Vector2, dir: Vector2, length: float, alpha: float, seed_value: int, time: float) -> void:
	_mushroom(canvas, at, dir, length, 1.0, alpha, seed_value, time)
	if RootArt.noise(seed_value, 50) > 0.2:
		_mushroom(canvas, at + dir.orthogonal() * 6.0, dir.rotated(-0.35), length, 0.62, alpha, seed_value + 9, time)


static func _mushroom(canvas: CanvasItem, at: Vector2, dir: Vector2, length: float, size: float, alpha: float, seed_value: int, time: float) -> void:
	var up := dir.rotated(0.07 * sin(time * 0.6 + float(seed_value)))
	var side := up.orthogonal()
	var cap_radius := length * 0.42 * size
	var cap_height := length * 0.4 * size
	var top := at + up * length * 0.62 * size
	var ink := Color(RootArt.BARK_DARK, alpha)
	canvas.draw_line(at, top, ink, 6.4 * size)
	canvas.draw_line(at, top, Color(STEM, alpha), 3.6 * size)
	canvas.draw_colored_polygon(_dome(top - up * 1.4, side, up, cap_radius + 1.4, cap_height + 2.8), ink)
	canvas.draw_colored_polygon(_dome(top, side, up, cap_radius, cap_height), Color(CAP, alpha))
	canvas.draw_colored_polygon(_dome(top + up * cap_height * 0.45, side, up, cap_radius * 0.72, cap_height * 0.46), Color(CAP_LIGHT, alpha))
	canvas.draw_circle(top + up * cap_height * 0.32 + side * cap_radius * 0.5, 1.5 * size, Color(CAP_DOT, alpha))
	canvas.draw_circle(top + up * cap_height * 0.62 - side * cap_radius * 0.2, 1.8 * size, Color(CAP_DOT, alpha))


# Bramble mark: a little thorn stub on the surface.
static func _stub(canvas: CanvasItem, at: Vector2, dir: Vector2, alpha: float) -> void:
	var side := dir.orthogonal() * 1.1
	var tip := at + dir * 2.8
	var points := PackedVector2Array([at + side, tip, at - side])
	canvas.draw_colored_polygon(points, Color(ROSE_TIP, alpha * 0.85))
	canvas.draw_polyline(_closed(points), Color(RootArt.BARK_DARK, alpha * 0.8), 0.8, true)


# Moonseed mark: a pale round crater.
static func _crater(canvas: CanvasItem, at: Vector2, alpha: float) -> void:
	canvas.draw_circle(at, 1.6, Color(0.71, 0.56, 0.32, alpha * 0.85))
	canvas.draw_circle(at + Vector2(-0.3, -0.3), 1.1, Color(0.9, 0.83, 0.6, alpha * 0.9))


# Hoarfrost mark: a white rime patch.
static func _rime(canvas: CanvasItem, at: Vector2, alpha: float) -> void:
	canvas.draw_colored_polygon(_ellipse(at, 3.0, 1.2), Color(0.96, 0.99, 1.0, alpha * 0.85))


# Fairy ring mark: violet spore dots.
static func _spores(canvas: CanvasItem, at: Vector2, alpha: float) -> void:
	canvas.draw_circle(at, 0.9, Color(CAP, alpha))
	canvas.draw_circle(at + Vector2(2.0, 1.2), 0.7, Color(CAP_LIGHT, alpha))
	canvas.draw_circle(at + Vector2(-1.4, 1.8), 0.7, Color(CAP, alpha))


static func _crest(canvas: CanvasItem, family: String, alpha: float) -> void:
	canvas.draw_circle(CREST, 5.4, Color(BACKING, alpha))
	match family:
		"bramble":
			# Tiny rose with two thorns.
			for petal in range(5):
				canvas.draw_circle(CREST + Vector2.RIGHT.rotated(TAU * petal / 5.0) * 1.9, 1.5, Color(PETAL, alpha))
			canvas.draw_circle(CREST, 1.0, Color(CENTRE, alpha))
			_spike(canvas, CREST + Vector2(-3.0, 1.2), CREST + Vector2(-5.2, -1.4), alpha)
			_spike(canvas, CREST + Vector2(3.0, -1.2), CREST + Vector2(5.2, 1.4), alpha)
		"moonseed":
			# Crescent moon: a gold disc with a dark bite out of its upper right.
			canvas.draw_circle(CREST, 3.9, Color(SHADE, alpha))
			canvas.draw_circle(CREST + Vector2(-0.5, -0.5), 3.4, Color(CREAM, alpha))
			canvas.draw_circle(CREST + Vector2(1.5, -1.2), 3.0, Color(BACKING, alpha))
		"hoarfrost":
			# Six-armed snowflake: three thick arms through the centre.
			for arm_index in range(3):
				var arm := Vector2.from_angle(PI * (arm_index / 3.0 + 0.5)) * 4.9
				canvas.draw_line(CREST - arm, CREST + arm, Color(ICE_LIGHT, alpha), 1.5, true)
			canvas.draw_circle(CREST, 1.8, Color(ICE_LIGHT, alpha))
		"fairy_ring":
			# A toadstool cap seen from above.
			canvas.draw_circle(CREST, 4.4, Color(CAP, alpha))
			canvas.draw_circle(CREST + Vector2(-0.6, -0.8), 3.2, Color(CAP_LIGHT, alpha))
			for dot in range(3):
				canvas.draw_circle(CREST + Vector2.from_angle(TAU * dot / 3.0 - 0.5) * 2.3, 1.1, Color(CAP_DOT, alpha))


static func _spike(canvas: CanvasItem, base: Vector2, tip: Vector2, alpha: float) -> void:
	var side := (tip - base).normalized().orthogonal() * 0.9
	var points := PackedVector2Array([base + side, tip, base - side])
	canvas.draw_colored_polygon(points, Color(ROSE_TIP, alpha))
	canvas.draw_polyline(_closed(points), Color(RootArt.BARK_DARK, alpha), 0.8, true)
