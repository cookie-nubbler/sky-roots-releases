extends RefCounted

# Shared living-wood drawing: gnarled outlines, rootlets, sprouts and HUD frames.
# Every wobble is seeded by position, so shapes are irregular but never jitter.

const BARK := Color("#8c6239")
const BARK_DARK := Color("#2c1b10")
const BARK_LIGHT := Color("#d9ae74")
const SPROUT := Color("#9fd65c")


static func noise(seed_value: int, index: int) -> float:
	return float(absi(hash(Vector2i(seed_value, index))) % 2001) / 1000.0 - 1.0


# Roughens a closed outline by nudging extra points along each edge.
static func gnarl(points: PackedVector2Array, seed_value: int, amount: float) -> PackedVector2Array:
	var rough := PackedVector2Array()
	var counter := 0
	for index in range(points.size()):
		var from := points[index]
		var to := points[(index + 1) % points.size()]
		var pieces := maxi(1, int(from.distance_to(to) / 7.0))
		var normal := (to - from).orthogonal().normalized()
		for piece in range(pieces):
			var nudge := 0.0 if piece == 0 else noise(seed_value, counter) * amount
			rough.append(from.lerp(to, float(piece) / pieces) + normal * nudge)
			counter += 1
	# A nudge can fold a very thin part over itself, which cannot be filled.
	return points if Geometry2D.triangulate_polygon(rough).is_empty() else rough


# A thin, curling, tapering offshoot that sways, sometimes ending in a leaf.
static func rootlet(
	canvas: CanvasItem, start: Vector2, direction: Vector2, length: float,
	seed_value: int, color: Color, leafy: bool
) -> void:
	var time := Time.get_ticks_msec() * 0.0015
	var point := start
	var heading := direction.angle()
	for step in range(4):
		heading += noise(seed_value, step) * 0.6 + sin(time + seed_value % 7 + step) * 0.07
		var next := point + Vector2.RIGHT.rotated(heading) * length * 0.25
		canvas.draw_line(point, next, color, maxf(1.0, 3.0 - step * 0.7), true)
		point = next
	if leafy:
		leaf(canvas, point, heading + sin(time * 1.3 + seed_value % 5) * 0.25, color.a)


static func leaf(canvas: CanvasItem, stem: Vector2, angle: float, alpha: float) -> void:
	var along := Vector2.RIGHT.rotated(angle)
	var side := along.orthogonal() * 3.0
	canvas.draw_colored_polygon(
		PackedVector2Array([stem, stem + along * 4.0 + side, stem + along * 9.0, stem + along * 4.0 - side]),
		Color(SPROUT, alpha)
	)
	canvas.draw_line(stem, stem + along * 7.0, Color(SPROUT.darkened(0.35), alpha), 1.0)


# A dark backing panel wrapped in two twisting roots. unit is one screen pixel.
static func frame(canvas: CanvasItem, rect: Rect2, unit: float) -> void:
	var seed_base := int(rect.size.x / unit) * 31 + int(rect.size.y / unit)
	var around := _round_rect(rect, minf(20.0 * unit, minf(rect.size.x, rect.size.y) * 0.36), 20.0 * unit)
	# A shadow that fades outwards, so the panel does not end in a hard line.
	var closed := around.duplicate()
	closed.append(around[0])
	for spread: float in [34.0, 25.0, 17.0, 11.0]:
		canvas.draw_polyline(closed, Color(0.02, 0.04, 0.04, 0.11), spread * unit, true)
	for strand in range(2):
		var path := PackedVector2Array()
		for index in range(around.size()):
			var outward := (around[(index + 1) % around.size()] - around[index - 1]).orthogonal().normalized()
			path.append(around[index] + outward * noise(seed_base + strand * 997, index) * 4.0 * unit)
		if strand == 0:
			canvas.draw_colored_polygon(path, Color(0.05, 0.09, 0.09, 0.84))
		path.append(path[0])
		var width := (6.0 if strand == 0 else 2.5) * unit
		canvas.draw_polyline(path, BARK_DARK, width + 3.0 * unit, true)
		canvas.draw_polyline(path, BARK if strand == 0 else BARK_LIGHT, width, true)
		if strand == 1:
			continue
		# Knots and offshoots along the main root.
		for index in range(2, path.size() - 1, 4):
			var key := seed_base + index * 13
			canvas.draw_circle(path[index], (3.0 + noise(key, 1) * 1.5) * unit, BARK)
			var outward := (path[index] - rect.get_center()).normalized()
			canvas.draw_set_transform(path[index], 0.0, Vector2.ONE * unit)
			rootlet(canvas, Vector2.ZERO, outward.rotated(noise(key, 2)), 13.0 + noise(key, 3) * 5.0, key, BARK, index % 8 == 2)
			canvas.draw_set_transform(Vector2.ZERO)


# Points around a rectangle with round corners, starting after the top left one.
static func _round_rect(rect: Rect2, radius: float, spacing: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var inner := rect.grow(-radius)
	var corners := [Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y), inner.position]
	for corner in range(4):
		for step in range(4):
			points.append(corners[corner] + Vector2.UP.rotated((corner + step / 3.0) * PI * 0.5) * radius)
		var from := points[-1]
		var to: Vector2 = corners[(corner + 1) % 4] + Vector2.UP.rotated((corner + 1) * PI * 0.5) * radius
		var pieces := maxi(1, int(from.distance_to(to) / spacing))
		for piece in range(1, pieces):
			points.append(from.lerp(to, float(piece) / pieces))
	return points


# A quadratic curve as a list of points.
static func curve(from: Vector2, control: Vector2, to: Vector2, pieces: int) -> PackedVector2Array:
	var path := PackedVector2Array()
	for index in range(pieces + 1):
		var along := float(index) / pieces
		path.append(from.lerp(control, along).lerp(control.lerp(to, along), along))
	return path


# Nudges the inner points of a path sideways, leaving both ends where they are.
static func wobble(path: PackedVector2Array, seed_value: int, amount: float) -> PackedVector2Array:
	var bent := path.duplicate()
	for index in range(1, path.size() - 1):
		var normal := (path[index + 1] - path[index - 1]).orthogonal().normalized()
		bent[index] = path[index] + normal * noise(seed_value, index) * amount
	return bent


# Fills the band between two lines of equal length, blending from one colour to the other.
static func strip(
	canvas: CanvasItem, upper: PackedVector2Array, lower: PackedVector2Array,
	upper_color: Color, lower_color: Color
) -> void:
	var count := mini(upper.size(), lower.size())
	if count < 2:
		return
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for index in range(count):
		points.append(upper[index])
		points.append(lower[index])
		colors.append(upper_color)
		colors.append(lower_color)
		if index > 0:
			var corner := index * 2
			indices.append_array([corner - 2, corner - 1, corner, corner - 1, corner + 1, corner])
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, points, colors)


# A strand of changing width along a path. widths holds one full width per point.
static func ribbon(
	canvas: CanvasItem, path: PackedVector2Array, widths: PackedFloat32Array,
	left_color: Color, right_color: Color
) -> void:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for index in range(path.size()):
		var ahead := path[mini(index + 1, path.size() - 1)]
		var behind := path[maxi(index - 1, 0)]
		var side := (ahead - behind).orthogonal().normalized() * widths[index] * 0.5
		left.append(path[index] + side)
		right.append(path[index] - side)
	strip(canvas, left, right, left_color, right_color)


# A piece of wood: dark outline, round ends, and one lit side.
static func limb(
	canvas: CanvasItem, path: PackedVector2Array, start_width: float, end_width: float,
	color: Color, outline: float = 2.0
) -> void:
	if path.size() < 2:
		return
	var widths := PackedFloat32Array()
	var outer := PackedFloat32Array()
	for index in range(path.size()):
		var width := lerpf(start_width, end_width, float(index) / (path.size() - 1))
		widths.append(width)
		outer.append(width + outline * 2.0)
	var dark := Color(BARK_DARK, color.a)
	var last := path.size() - 1
	canvas.draw_circle(path[0], outer[0] * 0.5, dark)
	canvas.draw_circle(path[last], outer[last] * 0.5, dark)
	ribbon(canvas, path, outer, dark, dark)
	canvas.draw_circle(path[0], widths[0] * 0.5, color)
	canvas.draw_circle(path[last], widths[last] * 0.5, color)
	ribbon(canvas, path, widths, Color(color.lightened(0.22), color.a), Color(color.darkened(0.28), color.a))
