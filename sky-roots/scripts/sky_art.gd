extends RefCounted

# Night sky, moon, clouds, parallax hills and fireflies behind the lobby tree.
# Positions are world coordinates; offset maps them to canvas space. Everything
# is seeded so it never shimmers, and the middle of the sky stays dark and calm.

const RootArt := preload("res://scripts/root_art.gd")

const SKY_TOP := -320.0
const SKY_DEEP := Color("#0f1b24")
const SKY_MID := Color("#17303a")
const SKY_DUSK := Color("#3a3440")
const SKY_SMOKE := Color("#4e3c40")
const SKY_EMBER := Color("#6b4a3e")
const HILL_FAR := Color("#22343c")
const HILL_MID := Color("#1b2b31")
const HILL_NEAR := Color("#152227")
const MOON_CREAM := Color("#ece3c4")
const STAR_COUNT := 70
const MAP_WIDTH := 2400.0

static var _star_table := PackedFloat32Array()


# Paints the gradient, stars, moon, clouds, the three hill layers and the mist.
static func sky(canvas: CanvasItem, offset: Vector2, view: Rect2, soil_line: float, time: float) -> void:
	_gradient(canvas, offset, view, soil_line)
	_stars(canvas, offset, view, time)
	_moon(canvas, offset, view)
	_clouds(canvas, offset, view, time)
	# Parallax: a layer's canvas x is world x + offset.x * (1 - factor), so far layers move less.
	_hill_layer(canvas, offset, view, soil_line, 0.5, 0, HILL_FAR)
	_hill_layer(canvas, offset, view, soil_line, 0.3, 1, HILL_MID)
	_mist(canvas, offset, view, soil_line)
	_hill_layer(canvas, offset, view, soil_line, 0.12, 2, HILL_NEAR)


# Wandering warm specks between world x 700 and 1700, each pulsing on its own cycle.
static func fireflies(canvas: CanvasItem, offset: Vector2, view: Rect2, soil_line: float, time: float) -> void:
	var fly_color := Color("#d7e77a")
	for index in range(16):
		var phase_x := RootArt.noise(103, index) * TAU
		var phase_y := RootArt.noise(107, index) * TAU
		var world := Vector2(
			1200.0 + 380.0 * sin(time * (0.05 + 0.02 * _unit(109, index)) + phase_x)
				+ 120.0 * sin(time * (0.13 + 0.04 * _unit(113, index)) + phase_x * 1.7),
			165.0 + 80.0 * sin(time * (0.09 + 0.03 * _unit(127, index)) + phase_y)
				+ 35.0 * sin(time * (0.21 + 0.05 * _unit(131, index)) + phase_y * 0.6)
		)
		if not view.has_point(world):
			continue
		var pulse := 0.5 + 0.5 * sin(time * (0.3 + 0.2 * _unit(137, index)) + phase_y)
		var alpha := pow(clampf((pulse - 0.2) / 0.8, 0.0, 1.0), 1.6)
		if alpha <= 0.01:
			continue
		var point := world + offset
		canvas.draw_circle(point, 9.0, Color(fly_color, 0.05 * alpha))
		canvas.draw_circle(point, 4.5, Color(fly_color, 0.18 * alpha))
		canvas.draw_circle(point, 1.0, Color(Color("#f2f7b8"), 0.9 * alpha))


# Maps noise from -1..1 to 0..1.
static func _unit(seed_value: int, index: int) -> float:
	return RootArt.noise(seed_value, index) * 0.5 + 0.5


# Smooth 1D value noise between seeded cell values, returning -1..1.
static func _value_noise(seed_value: int, x: float) -> float:
	var cell := floorf(x)
	var fraction := x - cell
	var smooth := fraction * fraction * (3.0 - 2.0 * fraction)
	var a := RootArt.noise(seed_value, int(cell))
	var b := RootArt.noise(seed_value, int(cell) + 1)
	return lerpf(a, b, smooth)


static func _rise(seed_value: int, x: float) -> float:
	return _value_noise(seed_value, x) * 0.5 + 0.5


# Height of the rounded bump in the cell that holds xw. Each cell gets its own
# radius and height from a cheap sine, so the hedge is irregular without any lookup.
static func _bump(
	xw: float, spacing: float, seed_value: int,
	radius_min: float, radius_range: float, height_min: float, height_range: float
) -> float:
	var cell := floori(xw / spacing)
	var phase := float(cell) * 12.9898 + float(seed_value)
	var radius := minf(spacing * 0.5, radius_min + radius_range * (0.5 + 0.5 * sin(phase * 1.7)))
	var height := height_min + height_range * (0.5 + 0.5 * sin(phase * 3.1))
	var along := (xw - (float(cell) + 0.5) * spacing) / radius
	if absf(along) >= 1.0:
		return 0.0
	return height * sqrt(1.0 - along * along)


# Ridge heights in world space. Kind 0 is far rolling hills, 1 is middle hills, 2 is the hedge.
static func _ridge_y(kind: int, xw: float, soil_line: float) -> float:
	if kind == 0:
		return soil_line - 92.0 - 46.0 * _rise(41, xw / 300.0)
	if kind == 1:
		return soil_line - 52.0 - 30.0 * _rise(47, xw / 220.0) - 8.0 * _rise(49, xw / 70.0)
	var big := _bump(xw, 78.0, 71, 30.0, 12.0, 30.0, 40.0)
	var small := _bump(xw, 37.0, 83, 14.0, 6.0, 14.0, 10.0)
	return soil_line - 20.0 - maxf(big, small)


# Vertical sky gradient, one strip per colour stop, clipped to the view.
static func _gradient(canvas: CanvasItem, offset: Vector2, view: Rect2, soil_line: float) -> void:
	var left := view.position.x + offset.x
	var right := view.end.x + offset.x
	var sky_bottom := soil_line + 5.0
	if view.position.y < SKY_TOP:
		canvas.draw_rect(
			Rect2(left, view.position.y + offset.y, right - left, SKY_TOP - view.position.y), SKY_DEEP
		)
	var stops_y: Array[float] = [SKY_TOP, 60.0, 220.0, maxf(230.0, soil_line - 20.0), sky_bottom]
	var stops_c: Array[Color] = [SKY_DEEP, SKY_MID, SKY_DUSK, SKY_SMOKE, SKY_EMBER]
	for index in range(stops_y.size() - 1):
		var band_top := maxf(stops_y[index], view.position.y)
		var band_bottom := minf(stops_y[index + 1], minf(view.end.y, sky_bottom))
		if band_bottom <= band_top:
			continue
		var span := stops_y[index + 1] - stops_y[index]
		var top_color := stops_c[index].lerp(stops_c[index + 1], (band_top - stops_y[index]) / span)
		var bottom_color := stops_c[index].lerp(stops_c[index + 1], (band_bottom - stops_y[index]) / span)
		var upper := PackedVector2Array([Vector2(left, band_top + offset.y), Vector2(right, band_top + offset.y)])
		var lower := PackedVector2Array([Vector2(left, band_bottom + offset.y), Vector2(right, band_bottom + offset.y)])
		RootArt.strip(canvas, upper, lower, top_color, bottom_color)


# Seeded stars fixed to the world, fading toward the horizon, four-point ones among them.
static func _stars(canvas: CanvasItem, offset: Vector2, view: Rect2, time: float) -> void:
	var cream := Color("#e8efe0")
	if _star_table.is_empty():
		_build_stars()
	for index in range(STAR_COUNT):
		var row := index * 6
		var world := Vector2(_star_table[row], _star_table[row + 1])
		if not view.grow(10.0).has_point(world):
			continue
		var fade := clampf((-28.0 - world.y) / 140.0, 0.0, 1.0)
		var twinkle := 0.62 + 0.38 * sin(time * _star_table[row + 2] + _star_table[row + 3])
		var alpha := fade * twinkle * _star_table[row + 4]
		if alpha <= 0.01:
			continue
		var point := world + offset
		if index < 6:
			_sparkle(canvas, point, _star_table[row + 5], Color(cream, alpha * 1.1))
		else:
			canvas.draw_circle(point, _star_table[row + 5], Color(cream, alpha))


# Star position, twinkle speed and phase, brightness and size, flattened for speed.
static func _build_stars() -> void:
	for index in range(STAR_COUNT):
		_star_table.append(_unit(7, index) * MAP_WIDTH)
		_star_table.append(-318.0 + _unit(11, index) * 290.0)
		_star_table.append(0.4 + 0.5 * _unit(13, index))
		_star_table.append(RootArt.noise(17, index) * TAU)
		_star_table.append(0.55 + 0.4 * _unit(19, index))
		if index < 6:
			_star_table.append(3.5 + 1.5 * _unit(23, index))
		else:
			_star_table.append(0.7 + 0.5 * _unit(29, index))


# A four-point star with concave sides.
static func _sparkle(canvas: CanvasItem, centre: Vector2, radius: float, color: Color) -> void:
	var waist := radius * 0.22
	canvas.draw_colored_polygon(PackedVector2Array([
		centre + Vector2(0, -radius), centre + Vector2(waist, -waist), centre + Vector2(radius, 0),
		centre + Vector2(waist, waist), centre + Vector2(0, radius), centre + Vector2(-waist, waist),
		centre + Vector2(-radius, 0), centre + Vector2(-waist, -waist),
	]), color)


# A lumpy pale moon with faint craters and a soft three-step glow.
static func _moon(canvas: CanvasItem, offset: Vector2, view: Rect2) -> void:
	var world := Vector2(1545.0, -45.0)
	if not view.grow(90.0).has_point(world):
		return
	var centre := world + offset
	for ring in range(3):
		canvas.draw_circle(centre, 46.0 + 16.0 * ring, Color(MOON_CREAM, 0.035 - 0.008 * ring))
	canvas.draw_circle(centre, 50.0, Color(MOON_CREAM, 0.025))
	canvas.draw_circle(centre, 41.0, Color(MOON_CREAM, 0.04))
	canvas.draw_colored_polygon(_ellipse(centre, 34.0, 34.0, 29, 40, 0.03), MOON_CREAM)
	var crater := Color("#cfc39f", 0.6)
	canvas.draw_colored_polygon(_ellipse(centre + Vector2(-11, -8), 6.5, 5.5, 37, 9, 0.2), crater)
	canvas.draw_colored_polygon(_ellipse(centre + Vector2(9, 6), 4.5, 4.0, 41, 9, 0.2), crater)
	canvas.draw_colored_polygon(_ellipse(centre + Vector2(-4, 13), 3.0, 2.5, 43, 9, 0.2), crater)


# Thin long clouds of overlapping soft lenses that drift and wrap over the map width.
static func _clouds(canvas: CanvasItem, offset: Vector2, view: Rect2, time: float) -> void:
	var cloud_color := Color(0.58, 0.68, 0.70)
	for index in range(6):
		var start := _unit(31, index) * MAP_WIDTH
		var speed := 1.5 + _unit(33, index)
		var lane := -262.0 + 120.0 * _unit(37, index)
		var half_width := 150.0 + 90.0 * _unit(39, index)
		var thickness := 6.0 + 4.0 * _unit(43, index)
		var drift := fposmod(start + time * speed, MAP_WIDTH)
		for wrap in range(-1, 2):
			var centre_x := drift + wrap * MAP_WIDTH
			if centre_x + half_width < view.position.x or centre_x - half_width > view.end.x:
				continue
			for layer in range(2):
				var grow := 1.0 + 0.6 * layer
				var alpha := 0.045 - 0.02 * layer
				for piece in range(2):
					var along := float(piece) * 2.0 - 1.0
					var seed_value := 300 + index * 9 + piece * 3 + layer
					var world := Vector2(
						centre_x + along * half_width * 0.8 + 10.0 * RootArt.noise(47, index * 3 + piece),
						lane + 6.0 * RootArt.noise(53, index * 3 + piece)
					)
					var rx := half_width * 0.55 * grow
					var ry := thickness * grow * (0.85 + 0.15 * _unit(59, index * 3 + piece))
					canvas.draw_colored_polygon(
						_ellipse(world + offset, rx, ry, seed_value, 12, 0.05), Color(cloud_color, alpha)
					)


# One layer of hills: a strip from the ridge line down to the soil, plus its trees.
static func _hill_layer(
	canvas: CanvasItem, offset: Vector2, view: Rect2, soil_line: float,
	factor: float, kind: int, color: Color
) -> void:
	var shift := offset.x * (1.0 - factor)
	var left := view.position.x + offset.x - 14.0
	var count := int((view.size.x + 28.0) / 14.0) + 2
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	for index in range(count):
		var canvas_x := left + index * 14.0
		var ridge := _ridge_y(kind, canvas_x - shift, soil_line)
		upper.append(Vector2(canvas_x, ridge + offset.y))
		lower.append(Vector2(canvas_x, soil_line + offset.y))
	RootArt.strip(canvas, upper, lower, color, color.darkened(0.12))
	if kind == 1:
		for index in range(0, count, 3):
			if RootArt.noise(73, index) < 0.1:
				continue
			var canvas_x := left + index * 14.0 + 7.0 * RootArt.noise(79, index)
			var base := Vector2(canvas_x, _ridge_y(1, canvas_x - shift, soil_line) + offset.y + 2.0)
			var height := 14.0 + 10.0 * _unit(83, index)
			_pine(canvas, base, height, 6.0 + 3.0 * _unit(89, index), color)
	elif kind == 2:
		_hedge_trees(canvas, offset, view, soil_line, shift, color)


# A small two-tier pine silhouette standing on a ridge.
static func _pine(canvas: CanvasItem, base: Vector2, height: float, width: float, color: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([
		base + Vector2(-width * 0.5, 0), base + Vector2(width * 0.5, 0), base + Vector2(0, -height * 0.62),
	]), color)
	canvas.draw_colored_polygon(PackedVector2Array([
		base + Vector2(-width * 0.34, -height * 0.3), base + Vector2(width * 0.34, -height * 0.3),
		base + Vector2(0, -height),
	]), color)


# Trees standing on the hedge, spaced by world position so they do not slide with the camera.
static func _hedge_trees(
	canvas: CanvasItem, offset: Vector2, view: Rect2, soil_line: float, shift: float, color: Color
) -> void:
	var low := floori((view.position.x - shift) / 230.0) - 1
	var high := ceili((view.end.x - shift) / 230.0) + 1
	for slot in range(low, high + 1):
		var world_x := slot * 230.0 + 90.0 * RootArt.noise(97, slot)
		var base := Vector2(world_x + shift, _ridge_y(2, world_x, soil_line) + offset.y + 2.0)
		_tree(canvas, base, 600 + slot, color)


# A bare tree with forked branches, or a leafy one with a cluster of crowns.
static func _tree(canvas: CanvasItem, base: Vector2, seed_value: int, color: Color) -> void:
	if RootArt.noise(seed_value, 2) > 0.0:
		canvas.draw_line(base, base + Vector2(0, -16), color, 3.0, true)
		var crown := base + Vector2(0, -26)
		canvas.draw_colored_polygon(_ellipse(crown, 18.0, 15.0, seed_value + 3, 10, 0.12), color)
		canvas.draw_colored_polygon(_ellipse(crown + Vector2(-12, 6), 11.0, 9.0, seed_value + 5, 10, 0.12), color)
		canvas.draw_colored_polygon(_ellipse(crown + Vector2(13, 4), 12.0, 10.0, seed_value + 7, 10, 0.12), color)
		return
	var height := 50.0 + 22.0 * _unit(seed_value, 1)
	var top := base + Vector2(4.0 * RootArt.noise(seed_value, 4), -height)
	var trunk := RootArt.curve(base, base + Vector2(-3.0, -height * 0.5), top, 4)
	canvas.draw_polyline(trunk, color, 4.0, true)
	canvas.draw_line(trunk[2], trunk[2] + Vector2(-22, -14), color, 2.0, true)
	canvas.draw_line(trunk[3], trunk[3] + Vector2(18, -18), color, 2.0, true)
	canvas.draw_line(trunk[3], trunk[3] + Vector2(-8, -26), color, 1.5, true)


# A pale band of mist lying just over the soil, transparent at its top edge.
static func _mist(canvas: CanvasItem, offset: Vector2, view: Rect2, soil_line: float) -> void:
	var shift := offset.x * 0.3
	var left := view.position.x + offset.x - 14.0
	var count := int((view.size.x + 28.0) / 14.0) + 2
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	for index in range(count):
		var canvas_x := left + index * 14.0
		var lift := 12.0 * _rise(67, (canvas_x - shift) / 160.0)
		upper.append(Vector2(canvas_x, soil_line - 46.0 - lift + offset.y))
		lower.append(Vector2(canvas_x, soil_line - 2.0 + offset.y))
	var mist_color := Color(0.75, 0.82, 0.80)
	RootArt.strip(canvas, upper, lower, Color(mist_color, 0.0), Color(mist_color, 0.11))


# Outline of a lumpy ellipse. Jitter is a fraction of the radius, applied by seed.
static func _ellipse(
	centre: Vector2, radius_x: float, radius_y: float, seed_value: int, points: int, jitter: float
) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for index in range(points):
		var angle := TAU * float(index) / points
		# A cheap sine stands in for noise here: this runs for every outline point each frame.
		var wobble := 1.0 + jitter * sin(float(index) * 2.7 + float(seed_value))
		outline.append(centre + Vector2(cos(angle) * radius_x, sin(angle) * radius_y) * wobble)
	return outline
