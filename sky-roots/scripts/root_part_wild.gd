extends RefCounted

# The roots of the Flytrap and Dandelion families, and Moonseed's tide.
# Each is recognisable by silhouette before colour. Only RootArt.noise adds variety.

const RootArt := preload("res://scripts/root_art.gd")
const RootPartSpecial := preload("res://scripts/root_part_special.gd")
const STALK := Color(0.42, 0.56, 0.27)
const MOUTH := Color(0.8, 0.25, 0.33)
const MOUTH_DEEP := Color(0.47, 0.11, 0.2)
const TOOTH := Color(0.96, 0.95, 0.8)
const DEW := Color(0.98, 0.86, 0.9)
const FLUFF := Color(0.99, 0.98, 0.94)
const PETAL := Color(0.98, 0.75, 0.22)
const FLOWER := Color(0.93, 0.5, 0.16)


static func draw(
	canvas: CanvasItem, part_id: String, to_canvas: Transform2D,
	color: Color, seed_value: int, time: float
) -> void:
	canvas.draw_set_transform_matrix(to_canvas)
	match part_id:
		"tide":
			_tide(canvas, color, seed_value, time)
		"sundew":
			_sundew(canvas, color, seed_value, time)
		"snapjaw":
			_snapjaw(canvas, color, seed_value, time)
		"pitcher":
			_pitcher(canvas, color, seed_value, time)
		"bladder":
			_bladder(canvas, color, seed_value, time)
		"runner":
			_runner(canvas, color, seed_value, time)
		"clock":
			_clock(canvas, color, seed_value, time)
		"stray":
			_stray(canvas, color, seed_value)
		"chimera":
			_chimera(canvas, color, seed_value, time)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _ink(alpha: float) -> Color:
	return Color(RootArt.BARK_DARK, alpha)


static func _disc(canvas: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	canvas.draw_circle(at, radius + 1.5, _ink(color.a))
	canvas.draw_circle(at, radius, color)


# A filled shape with a dark outline.
static func _shape(canvas: CanvasItem, points: PackedVector2Array, color: Color) -> void:
	canvas.draw_colored_polygon(points, color)
	var closed := points.duplicate()
	closed.append(points[0])
	canvas.draw_polyline(closed, _ink(color.a), 2.0, true)


# A round dandelion head: thin rays ending in fluff.
static func _fluff_ball(canvas: CanvasItem, at: Vector2, radius: float, alpha: float, turn: float) -> void:
	canvas.draw_circle(at, radius + 1.5, Color(_ink(alpha), alpha * 0.55))
	canvas.draw_circle(at, radius, Color(0.62, 0.6, 0.52, alpha * 0.55))
	for ring: float in [1.0, 0.62]:
		var rays := 11 if ring == 1.0 else 7
		for ray in range(rays):
			var out := Vector2.from_angle(TAU * ray / rays + turn + ring)
			var tip := at + out * radius * ring
			canvas.draw_line(at, tip, Color(FLUFF, alpha * 0.55), 0.8, true)
			canvas.draw_circle(tip, radius * 0.16, Color(FLUFF, alpha))
	canvas.draw_circle(at, radius * 0.24, Color(0.62, 0.45, 0.28, alpha))


# A dandelion flower: two rows of pointed petals.
static func _flower(canvas: CanvasItem, at: Vector2, radius: float, alpha: float) -> void:
	canvas.draw_circle(at, radius + 1.2, _ink(alpha))
	for ring: float in [1.0, 0.68]:
		var tint := Color(FLOWER if ring == 1.0 else PETAL, alpha)
		for petal in range(9):
			var out := Vector2.from_angle(TAU * petal / 9.0 + ring)
			var side := out.orthogonal() * radius * 0.24
			canvas.draw_colored_polygon(
				PackedVector2Array([at + side * 0.6, at + out * radius * ring * 0.7 + side, at + out * radius * ring * 1.12, at + out * radius * ring * 0.7 - side, at - side * 0.6]),
				tint
			)
	canvas.draw_circle(at, radius * 0.26, Color(FLOWER.darkened(0.2), alpha))


# Tide: a wave of pale moonlit water that rolls along a thin root.
static func _tide(canvas: CanvasItem, color: Color, seed_value: int, time: float) -> void:
	var alpha := color.a
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	var middle := PackedVector2Array()
	for index in range(25):
		var along := index / 24.0
		var taper := sin(minf(1.0, along * 1.15 + 0.12) * PI * 0.5) * (1.0 - pow(along, 4.0))
		var y := -8.0 * sin(along * TAU) * (1.0 - along * 0.4) + 2.0 * along * (1.0 - along) * 4.0
		var x := 116.0 * along
		upper.append(Vector2(x, y - 7.0 * taper - 1.2))
		middle.append(Vector2(x, y - 0.5))
		lower.append(Vector2(x, y + 7.0 * taper + 1.2))
	# The moon stands half behind the water.
	var moon := Vector2(66.0, -5.0)
	canvas.draw_circle(moon, 15.0, Color(1.0, 0.95, 0.75, alpha * 0.1))
	_disc(canvas, moon, 9.5, Color(1.0, 0.95, 0.76, alpha))
	canvas.draw_circle(moon + Vector2(-3.0, -4.0), 1.8, Color(0.85, 0.75, 0.5, alpha))
	canvas.draw_circle(moon + Vector2(3.5, -3.0), 1.2, Color(0.85, 0.75, 0.5, alpha))
	RootArt.strip(canvas, upper, middle, color.lightened(0.45), color)
	RootArt.strip(canvas, middle, lower, color, Color(0.36, 0.42, 0.72, alpha))
	canvas.draw_polyline(upper, _ink(alpha), 2.0, true)
	canvas.draw_polyline(lower, _ink(alpha), 2.0, true)
	# Foam sits along the crest.
	for index in range(4, 10):
		var foam := upper[index] + Vector2(0.0, -1.0)
		canvas.draw_circle(foam, 3.8 - 0.3 * absf(index - 6.5), _ink(alpha))
	for index in range(4, 10):
		var foam := upper[index] + Vector2(0.0, -1.0)
		canvas.draw_circle(foam, 2.6 - 0.3 * absf(index - 6.5), Color(FLUFF, alpha))
	for index in range(4):
		var along := fposmod(index / 4.0 + time * 0.09, 1.0)
		var point := middle[int(along * 24.0)]
		canvas.draw_circle(point, 1.4, Color(1.0, 1.0, 1.0, alpha * 0.8 * sin(along * PI)))
	RootPartSpecial._collar(canvas, color, _ink(alpha), seed_value)


# Sundew: a round leaf ringed with red hairs, each holding a drop of dew.
static func _sundew(canvas: CanvasItem, color: Color, seed_value: int, time: float) -> void:
	var alpha := color.a
	var pad := Vector2(48.0, 0.0)
	RootArt.limb(canvas, PackedVector2Array([Vector2.ZERO, Vector2(38.0, 0.0), Vector2(78.0, 0.0)]), 7.0, 4.0, Color(STALK, alpha), 1.5)
	for hair in range(16):
		var angle := TAU * hair / 16.0 + 0.08 * sin(time * 1.1 + hair)
		var reach := 19.0 + 2.0 * RootArt.noise(seed_value, hair)
		var tip := pad + Vector2.from_angle(angle) * reach
		canvas.draw_line(pad, tip, _ink(alpha), 3.4, true)
		canvas.draw_line(pad, tip, color, 1.7, true)
		canvas.draw_circle(tip, 3.2, _ink(alpha))
		canvas.draw_circle(tip, 2.4, Color(DEW, alpha))
		canvas.draw_circle(tip - Vector2(0.7, 0.7), 0.8, Color(1.0, 1.0, 1.0, alpha))
	_disc(canvas, pad, 11.5, Color(STALK.lightened(0.12), alpha))
	canvas.draw_circle(pad + Vector2(-1.0, -1.5), 8.0, Color(STALK.lightened(0.3), alpha))
	for hair in range(6):
		var at := pad + Vector2.from_angle(TAU * hair / 6.0 + 0.3) * 6.0
		canvas.draw_circle(at, 1.9, color)
		canvas.draw_circle(at - Vector2(0.4, 0.4), 0.8, Color(DEW, alpha))
	RootPartSpecial._collar(canvas, Color(STALK, alpha), _ink(alpha), seed_value)


# Snapjaw: a stem that opens into two toothed jaws with a red mouth between them.
static func _snapjaw(canvas: CanvasItem, color: Color, seed_value: int, time: float) -> void:
	var alpha := color.a
	var breath := 1.0 + 0.04 * sin(time * 1.2 + seed_value % 7)
	for side: float in [-1.0, 1.0]:
		var outer := RootArt.curve(Vector2(26.0, side * 2.0), Vector2(46.0, side * 46.0 * breath), Vector2(98.0, side * 34.0), 14)
		var inner := RootArt.curve(Vector2(40.0, 0.0), Vector2(56.0, side * 24.0), Vector2(98.0, side * 34.0), 14)
		for tooth in range(1, 6):
			var at := inner[tooth * 2 + 1]
			var along := (inner[tooth * 2 + 2] - inner[tooth * 2]).normalized()
			var tip := at + Vector2(3.0, -side * 11.0)
			var spike := PackedVector2Array([at - along * 2.6, tip, at + along * 2.6])
			canvas.draw_polyline(spike, _ink(alpha), 3.0, true)
			canvas.draw_colored_polygon(spike, Color(TOOTH, alpha))
		var gum := PackedVector2Array()
		for index in range(outer.size()):
			gum.append(outer[index].lerp(inner[index], 0.5))
		RootArt.strip(canvas, outer, gum, color.lightened(0.15), color.darkened(0.12))
		RootArt.strip(canvas, gum, inner, Color(MOUTH, alpha), Color(MOUTH_DEEP, alpha))
		canvas.draw_polyline(outer, _ink(alpha), 2.0, true)
		canvas.draw_polyline(inner, _ink(alpha), 1.6, true)
	RootArt.limb(canvas, PackedVector2Array([Vector2.ZERO, Vector2(20.0, 0.0), Vector2(42.0, 0.0)]), 9.0, 7.0, color, 1.6)
	RootPartSpecial._collar(canvas, color, _ink(alpha), seed_value)


# Pitcher: a hanging jug with a red rim, a lid and stripes, half full.
static func _pitcher(canvas: CanvasItem, color: Color, seed_value: int, time: float) -> void:
	var alpha := color.a
	RootArt.limb(canvas, PackedVector2Array([Vector2.ZERO, Vector2(12.0, 0.0), Vector2(26.0, 0.0)]), 7.0, 6.0, Color(STALK, alpha), 1.5)
	var upper := PackedVector2Array([Vector2(20.0, -3.0), Vector2(30.0, -13.0), Vector2(42.0, -16.0), Vector2(56.0, -14.0), Vector2(70.0, -14.0)])
	var middle := PackedVector2Array([Vector2(20.0, 0.0), Vector2(30.0, 0.0), Vector2(42.0, 0.0), Vector2(56.0, 0.0), Vector2(70.0, 0.0)])
	var lower := PackedVector2Array([Vector2(20.0, 3.0), Vector2(30.0, 13.0), Vector2(42.0, 16.0), Vector2(56.0, 14.0), Vector2(70.0, 14.0)])
	RootArt.strip(canvas, upper, middle, color.lightened(0.28), color)
	RootArt.strip(canvas, middle, lower, color, color.darkened(0.35))
	for stripe in range(4):
		var y := -9.0 + stripe * 6.0
		canvas.draw_polyline(
			RootArt.curve(Vector2(30.0, y * 0.7), Vector2(48.0, y * 1.3), Vector2(66.0, y), 8), Color(MOUTH, alpha * 0.7), 1.5, true
		)
	canvas.draw_polyline(upper, _ink(alpha), 2.0, true)
	canvas.draw_polyline(lower, _ink(alpha), 2.0, true)
	# The open mouth, seen a little from the side.
	var rim := PackedVector2Array()
	var hole := PackedVector2Array()
	for step in range(20):
		var out := Vector2.from_angle(TAU * step / 20.0)
		rim.append(Vector2(71.0, 0.0) + out * Vector2(6.5, 17.0))
		hole.append(Vector2(72.0, 0.0) + out * Vector2(3.6, 12.5))
	_shape(canvas, rim, Color(MOUTH, alpha))
	canvas.draw_colored_polygon(hole, Color(MOUTH_DEEP, alpha))
	var bubble := fposmod(time * 0.4 + RootArt.noise(seed_value, 1), 1.0)
	canvas.draw_circle(Vector2(72.0, 8.0 - 15.0 * bubble), 1.6, Color(0.93, 0.9, 0.55, alpha * (1.0 - bubble)))
	# The lid stands open, hinged on the rim.
	var lift := 1.5 * sin(time * 0.8 + seed_value % 5)
	_shape(canvas, PackedVector2Array([
		Vector2(65.0, -13.0), Vector2(68.0, -22.0 + lift), Vector2(79.0, -28.0 + lift), Vector2(91.0, -25.0 + lift), Vector2(86.0, -17.0 + lift), Vector2(74.0, -14.0)
	]), color.lightened(0.1))
	RootPartSpecial._collar(canvas, Color(STALK, alpha), _ink(alpha), seed_value)


# Bladder: a see-through bag on a thread, with bubbles rising in it and a hair at its door.
static func _bladder(canvas: CanvasItem, color: Color, seed_value: int, time: float) -> void:
	var alpha := color.a
	var bag := Vector2(43.0, 0.0)
	RootArt.limb(canvas, PackedVector2Array([Vector2.ZERO, Vector2(46.0, 0.0), Vector2(92.0, 0.0)]), 5.0, 3.0, Color(STALK, alpha), 1.4)
	canvas.draw_circle(bag, 19.5, _ink(alpha))
	canvas.draw_circle(bag, 18.0, color.darkened(0.3))
	# The liquid sways a little.
	var level := 2.5 * sin(time * 0.9 + seed_value % 6)
	var liquid := PackedVector2Array()
	for step in range(17):
		liquid.append(bag + Vector2.from_angle(PI * step / 16.0) * 16.0)
	liquid[0].y += level
	liquid[16].y -= level
	canvas.draw_colored_polygon(liquid, Color(0.55, 0.85, 0.66, alpha))
	for index in range(4):
		var rise := fposmod(time * 0.22 + index * 0.27, 1.0)
		var x := RootArt.noise(seed_value, index) * 9.0
		canvas.draw_circle(bag + Vector2(x, 12.0 - 22.0 * rise), 1.4 + index % 2, Color(0.9, 1.0, 0.92, alpha * 0.8 * sin(rise * PI)))
	canvas.draw_arc(bag, 14.5, PI * 1.1, PI * 1.5, 10, Color(1.0, 1.0, 1.0, alpha * 0.7), 2.4, true)
	_disc(canvas, bag + Vector2(17.0, 0.0), 4.6, Color(MOUTH, alpha))
	canvas.draw_circle(bag + Vector2(17.5, 0.0), 2.4, Color(MOUTH_DEEP, alpha))
	for side: float in [-1.0, 1.0]:
		canvas.draw_polyline(
			RootArt.curve(bag + Vector2(18.0, side * 4.0), bag + Vector2(26.0, side * 8.0), bag + Vector2(30.0, side * 15.0), 6), _ink(alpha), 1.6, true
		)
	RootPartSpecial._collar(canvas, Color(STALK, alpha), _ink(alpha), seed_value)


# Runner: a long, thin runner with small leaf rosettes where it touches down.
static func _runner(canvas: CanvasItem, color: Color, seed_value: int, time: float) -> void:
	var alpha := color.a
	var path := PackedVector2Array()
	for index in range(41):
		var along := index / 40.0
		path.append(Vector2(215.0 * along, -3.6 * absf(sin(along * PI * 3.0)) + 0.6))
	RootArt.limb(canvas, path, 6.0, 3.4, color, 1.5)
	for knot in range(1, 3):
		var at := Vector2(215.0 * knot / 3.0, 0.6)
		for blade in range(5):
			var angle := -PI * (0.12 + 0.19 * blade) + 0.05 * sin(time + blade + knot)
			if blade == 2:
				continue
			var tip := at + Vector2.from_angle(angle) * (15.0 + 2.0 * RootArt.noise(seed_value, blade + knot * 5))
			var side := (tip - at).orthogonal().normalized() * 3.2
			var half := at.lerp(tip, 0.6)
			_shape(canvas, PackedVector2Array([at, half + side, tip, half - side]), Color(color.lightened(0.12 * (blade % 2)), alpha))
		for hair in range(3):
			var foot := at + Vector2(-5.0 + 5.0 * hair, 2.0)
			canvas.draw_line(foot, foot + Vector2(-1.0 + hair, 9.0), Color(color.darkened(0.35), alpha), 1.4, true)
		_flower(canvas, at + Vector2(0.0, -12.0), 6.0, alpha)
		canvas.draw_circle(at, 3.6, _ink(alpha))
		canvas.draw_circle(at, 2.4, color.lightened(0.2))
	RootPartSpecial._collar(canvas, color, _ink(alpha), seed_value)


# Clock: one stem that splits three ways, with a dandelion clock on the fork.
static func _clock(canvas: CanvasItem, color: Color, seed_value: int, time: float) -> void:
	var alpha := color.a
	var stem := Color(STALK.lightened(0.1), alpha)
	for end: Vector2 in [Vector2(88.0, -46.0), Vector2(88.0, 46.0), Vector2(104.0, 0.0)]:
		var arm := RootArt.curve(Vector2(40.0, 0.0), Vector2(62.0, end.y * 0.35), end, 12)
		RootArt.limb(canvas, arm, 6.0, 3.4, stem, 1.5)
	RootArt.limb(canvas, PackedVector2Array([Vector2.ZERO, Vector2(22.0, 0.0), Vector2(44.0, 0.0)]), 8.0, 6.5, stem, 1.6)
	_fluff_ball(canvas, Vector2(48.0, 0.0), 17.0, alpha, 0.06 * sin(time * 0.7 + seed_value % 6))
	# Two seeds have come loose and hang in the air.
	for index in range(2):
		var drift := fposmod(time * 0.12 + index * 0.5, 1.0)
		var at := Vector2(56.0 + 34.0 * drift, (-1.0 if index == 0 else 1.0) * (17.0 + 6.0 * sin(drift * 5.0)))
		var fade := alpha * sin(drift * PI)
		canvas.draw_line(at, at + Vector2(-2.0, 6.0), Color(FLUFF, fade), 1.0, true)
		for ray in range(5):
			canvas.draw_line(at, at + Vector2.from_angle(-PI * (0.1 + 0.2 * ray)) * 5.0, Color(FLUFF, fade), 1.0, true)
	RootPartSpecial._collar(canvas, stem, _ink(alpha), seed_value)


# Stray: a crooked root that wanders, with one flower and two toothed leaves.
static func _stray(canvas: CanvasItem, color: Color, seed_value: int) -> void:
	var alpha := color.a
	var wood := Color(color.lerp(RootArt.BARK_LIGHT, 0.55), alpha)
	var bends := [Vector2.ZERO, Vector2(28.0, -10.0), Vector2(46.0, -5.0), Vector2(66.0, 12.0), Vector2(84.0, 12.0), Vector2(106.0, 14.0)]
	var path := PackedVector2Array()
	for index in range(bends.size() - 1):
		var before: Vector2 = bends[maxi(index - 1, 0)]
		var after: Vector2 = bends[mini(index + 2, bends.size() - 1)]
		for step in range(6):
			path.append((bends[index] as Vector2).cubic_interpolate(bends[index + 1], before, after, step / 6.0))
	path.append(bends[-1])
	for leaf: Vector3 in [Vector3(24.0, -10.0, -2.2), Vector3(76.0, 13.0, 1.1)]:
		var at := Vector2(leaf.x, leaf.y)
		var out := Vector2.from_angle(leaf.z)
		var side := out.orthogonal()
		_shape(canvas, PackedVector2Array([
			at, at + out * 6.0 + side * 5.0, at + out * 8.0 + side * 2.0, at + out * 13.0 + side * 5.0, at + out * 14.0 + side * 1.8,
			at + out * 21.0, at + out * 14.0 - side * 1.8, at + out * 13.0 - side * 5.0, at + out * 8.0 - side * 2.0, at + out * 6.0 - side * 5.0,
		]), Color(STALK.lightened(0.15), alpha))
	RootArt.limb(canvas, path, 9.0, 4.0, wood, 1.6)
	_flower(canvas, Vector2(50.0, -5.0), 10.5, alpha)
	RootPartSpecial._collar(canvas, wood, _ink(alpha), seed_value)


# Chimera: two different roots twisted into one, meeting in a two-coloured flower.
static func _chimera(canvas: CanvasItem, color: Color, seed_value: int, time: float) -> void:
	var alpha := color.a
	var strands: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]
	for index in range(37):
		var along := index / 36.0
		var swell := sin(minf(1.0, along * 6.0) * PI * 0.5) * (1.0 - pow(along, 6.0))
		var sway := 7.0 * sin(along * TAU * 1.5) * swell
		strands[0].append(Vector2(108.0 * along, sway))
		strands[1].append(Vector2(108.0 * along, -sway))
	var tints: Array[Color] = [Color(color, alpha), Color(0.42, 0.66, 0.74, alpha)]
	for strand in range(2):
		RootArt.limb(canvas, strands[strand], 6.5, 4.0, tints[strand], 1.5)
	# The first strand passes over again in the middle stretch, so the two look woven.
	var over := strands[0].slice(9, 16)
	for width: float in [8.6, 5.6]:
		var widths := PackedFloat32Array()
		widths.resize(over.size())
		widths.fill(width)
		var top := _ink(alpha) if width > 6.0 else tints[0].lightened(0.22)
		RootArt.ribbon(canvas, over, widths, top, _ink(alpha) if width > 6.0 else tints[0].darkened(0.28))
	var heart := Vector2(54.0, 0.0)
	var turn := 0.05 * sin(time * 0.8 + seed_value % 6)
	canvas.draw_circle(heart, 13.0, _ink(alpha))
	for petal in range(10):
		var out := Vector2.from_angle(TAU * (petal + 0.5) / 10.0 + turn - PI * 0.5)
		var side := out.orthogonal() * 3.0
		canvas.draw_colored_polygon(
			PackedVector2Array([heart, heart + out * 8.0 + side, heart + out * 14.0, heart + out * 8.0 - side]),
			(tints[0] if petal < 5 else tints[1]).lightened(0.12 + 0.12 * (petal % 2))
		)
	canvas.draw_circle(heart, 4.2, _ink(alpha))
	canvas.draw_circle(heart, 3.0, Color(FLUFF, alpha))
	RootPartSpecial._collar(canvas, tints[0], _ink(alpha), seed_value)
