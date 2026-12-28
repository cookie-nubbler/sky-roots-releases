extends RefCounted

# Underground cut-away: soil layers, the living turf line, and the boulders, loam
# and mulch patches that roots meet. Ground and surface take world positions and
# add offset to reach canvas space; rock, loam and mulch take canvas centres.
# Everything except the soil strips is batched into one triangle array per call,
# because a draw call per pebble or blade costs far more than the shapes themselves.

const RootArt := preload("res://scripts/root_art.gd")

const COLUMN := 16.0
const CELL := 96.0
const TURF_STEP := 8.0
const TUFT_STEP := 26.0
const MOUND_X := 1200.0
const TOPSOIL_BOTTOM := 390.0
const SUBSOIL_BOTTOM := 820.0
const CLAY_BOTTOM := 1350.0
const PEBBLES_PER_LAYER := [1, 2, 1, 0]
const OUTLINE := Color("#08110f")
const TURF_DARK := Color("#3f5f36")
const TURF_MID := Color("#5b8045")
const TURF_LIGHT := Color("#86a95a")
const LIGHT_DIR := Vector2(-0.70710678, -0.70710678)


# Collects coloured triangles so a whole feature is one RenderingServer call.
class Batch:
	var points := PackedVector2Array()
	var colours := PackedColorArray()
	var indices := PackedInt32Array()

	func tri(a: Vector2, b: Vector2, c: Vector2, colour: Color) -> void:
		tri3(a, colour, b, colour, c, colour)

	func tri3(a: Vector2, ca: Color, b: Vector2, cb: Color, c: Vector2, cc: Color) -> void:
		var first := points.size()
		points.append(a)
		points.append(b)
		points.append(c)
		colours.append(ca)
		colours.append(cb)
		colours.append(cc)
		indices.append(first)
		indices.append(first + 1)
		indices.append(first + 2)

	# For shapes that every edge can see from the centre (blobs, rocks, pebbles).
	func fan(centre: Vector2, polygon: PackedVector2Array, colour: Color) -> void:
		for k in range(polygon.size()):
			tri(centre, polygon[k], polygon[(k + 1) % polygon.size()], colour)

	# Any simple polygon, including crescents and curled leaves.
	func poly(polygon: PackedVector2Array, colour: Color) -> void:
		var pieces := Geometry2D.triangulate_polygon(polygon)
		for k in range(0, pieces.size(), 3):
			tri(polygon[pieces[k]], polygon[pieces[k + 1]], polygon[pieces[k + 2]], colour)

	func line(a: Vector2, b: Vector2, width: float, colour: Color) -> void:
		if a.distance_squared_to(b) < 0.0001:
			return
		var side := (b - a).normalized().orthogonal() * width * 0.5
		tri(a + side, b + side, b - side, colour)
		tri(a + side, b - side, a - side, colour)

	func path(trail: PackedVector2Array, width: float, colour: Color) -> void:
		for k in range(trail.size() - 1):
			line(trail[k], trail[k + 1], width, colour)

	# A tiny triangular speck for crumbs and glints; cheaper than a disc.
	func dot(at: Vector2, radius: float, colour: Color) -> void:
		tri(at + Vector2(-radius, radius * 0.8), at + Vector2(radius, radius * 0.8), at + Vector2(0.0, -radius * 1.2), colour)

	func disc(centre: Vector2, radius: float, colour: Color) -> void:
		var ring := PackedVector2Array()
		for k in range(6):
			ring.append(centre + Vector2.RIGHT.rotated(TAU * float(k) / 6.0) * radius)
		fan(centre, ring, colour)

	func flush(canvas: CanvasItem) -> void:
		if indices.is_empty():
			return
		RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, points, colours)


# World height of the ground line. Always within soil_line - 30 .. soil_line - 3, so the
# ground only rises above soil_line. Flattens to soil_line - 8 near the tree at x 1200.
static func surface_y(x: float, soil_line: float) -> float:
	var rolling := (
		sin(x * TAU / 900.0 + 0.7) * 0.5
		+ sin(x * TAU / 310.0 + 2.1) * 0.25
		+ sin(x * TAU / 120.0 + 4.4) * 0.15
		+ sin(x * TAU / 47.0 + 1.3) * 0.10
	)
	var height := lerpf(soil_line - 30.0, soil_line - 3.0, (rolling + 1.0) * 0.5)
	var mound := 1.0 - smoothstep(40.0, 90.0, absf(x - MOUND_X))
	height = lerpf(height, soil_line - 8.0, mound)
	return clampf(height, soil_line - 30.0, soil_line - 3.0)


static func ground(canvas: CanvasItem, offset: Vector2, view: Rect2, map_size: Vector2, soil_line: float) -> void:
	var grown := view.grow(40.0)
	var left := maxf(0.0, floorf(grown.position.x / COLUMN) * COLUMN)
	var right := minf(map_size.x, grown.end.x)
	var top := maxf(0.0, grown.position.y)
	var bottom := minf(map_size.y, grown.end.y)
	if right <= left or bottom <= top:
		return
	var xs := PackedFloat32Array()
	var x := left
	while x < right:
		xs.append(x)
		x += COLUMN
	xs.append(right)

	var surface_line := PackedVector2Array()
	for sample in xs:
		surface_line.append(Vector2(sample + offset.x, surface_y(sample, soil_line) + offset.y))
	var topsoil_edge := _boundary_line(xs, offset, TOPSOIL_BOTTOM, 0.4)
	var subsoil_edge := _boundary_line(xs, offset, SUBSOIL_BOTTOM, 2.2)
	var clay_edge := _boundary_line(xs, offset, CLAY_BOTTOM, 4.0)
	# The deep band runs to the view bottom, but never above the clay edge (strip needs lower >= upper).
	var deep_edge := PackedVector2Array()
	for index in range(xs.size()):
		deep_edge.append(Vector2(xs[index] + offset.x, maxf(bottom + offset.y, clay_edge[index].y + 1.0)))

	if top < TOPSOIL_BOTTOM + 25.0:
		RootArt.strip(canvas, surface_line, topsoil_edge, Color("#3d2c1e"), Color("#33261b"))
	if top < SUBSOIL_BOTTOM + 25.0:
		RootArt.strip(canvas, topsoil_edge, subsoil_edge, Color("#2e251c"), Color("#2a231b"))
	if top < CLAY_BOTTOM + 25.0:
		RootArt.strip(canvas, subsoil_edge, clay_edge, Color("#30231d"), Color("#281f1b"))
	RootArt.strip(canvas, clay_edge, deep_edge, Color("#211f1f"), Color("#191a1c"))

	var batch := Batch.new()
	var first_cx := floori(left / CELL)
	var last_cx := floori(right / CELL)
	var first_cy := floori(top / CELL)
	var last_cy := floori(bottom / CELL)
	for cy in range(first_cy, last_cy + 1):
		for cx in range(first_cx, last_cx + 1):
			var origin := Vector2(float(cx), float(cy)) * CELL
			var centre := origin + Vector2(CELL, CELL) * 0.5
			if origin.y + CELL < surface_y(centre.x, soil_line):
				continue
			_cell_detail(batch, offset, cx, cy, origin, _layer_for(centre.y), soil_line)
	batch.flush(canvas)


# The living edge: dark outline, a drooping mossy turf cap, grass tufts and small extras.
static func surface(canvas: CanvasItem, offset: Vector2, view: Rect2, soil_line: float, time: float) -> void:
	var grown := view.grow(40.0)
	if grown.end.y < soil_line - 40.0 or grown.position.y > soil_line + 40.0:
		return
	var top := PackedVector2Array()
	var lower := PackedVector2Array()
	var x := floorf(grown.position.x / TURF_STEP) * TURF_STEP
	while x <= grown.end.x:
		var at := Vector2(x, surface_y(x, soil_line)) + offset
		var thick := 8.0 + 1.2 * sin(x * 0.031 + 0.7) + 0.6 * sin(x * 0.13 + 2.0)
		var droop := maxf(0.0, sin(x * 0.021 + 1.9)) * 4.0 + maxf(0.0, sin(x * 0.067)) * 2.0
		top.append(at)
		lower.append(at + Vector2(0.0, thick + droop))
		x += TURF_STEP
	if top.size() < 2:
		return

	var dark_top := PackedVector2Array()
	var dark_lower := PackedVector2Array()
	var highlight := PackedVector2Array()
	for index in range(top.size()):
		dark_top.append(top[index] + Vector2(0.0, -1.5))
		dark_lower.append(lower[index] + Vector2(0.0, 1.5))
		highlight.append(top[index] + Vector2(0.0, 0.8))
	canvas.draw_polyline(dark_top, OUTLINE, 2.5, true)
	canvas.draw_polyline(dark_lower, OUTLINE, 3.0, true)
	RootArt.strip(canvas, top, lower, TURF_MID, TURF_DARK)
	canvas.draw_polyline(highlight, TURF_LIGHT, 1.8, true)

	var batch := Batch.new()

	var first_slot := floori(grown.position.x / TUFT_STEP)
	var last_slot := ceili(grown.end.x / TUFT_STEP)
	for slot in range(first_slot, last_slot + 1):
		var base_x := float(slot) * TUFT_STEP + RootArt.noise(3, slot) * 7.0
		# Keep the tree's mound clear of grass and extras.
		if absf(base_x - MOUND_X) < 45.0:
			continue
		var base := Vector2(base_x, surface_y(base_x, soil_line)) + offset
		if RootArt.noise(5, slot) > -0.35:
			_tuft(batch, base, slot, time)
		if RootArt.noise(17, slot) > 0.62:
			_extra(batch, base + Vector2(RootArt.noise(18, slot) * 5.0, 0.0), slot)
	batch.flush(canvas)


static func rock(canvas: CanvasItem, center: Vector2, radius: float, seed_value: int) -> void:
	var sides := 8 + int((RootArt.noise(seed_value, 0) + 1.0) * 1.5)
	var body := PackedVector2Array()
	for k in range(sides):
		var angle := TAU * float(k) / float(sides) + RootArt.noise(seed_value, 10 + k) * 0.12
		var reach := radius * (0.9 + 0.05 * (RootArt.noise(seed_value, 30 + k) + 1.0))
		body.append(center + Vector2.RIGHT.rotated(angle) * reach)

	# Fills first; lines and details are drawn after so they sit on top.
	var batch := Batch.new()
	var shadow_offset := Vector2(radius * 0.14, radius * 0.22)
	var shade := PackedVector2Array()
	for point in body:
		shade.append(center + shadow_offset + (point - center) * 1.15)
	batch.fan(center + shadow_offset, shade, Color(0.0, 0.02, 0.02, 0.18))

	# Outline is the body scaled 3.5% outward, so the silhouette stays within 0.86..1.04 of radius.
	var outline := PackedVector2Array()
	for point in body:
		outline.append(center + (point - center) * 1.035)
	batch.fan(center, outline, OUTLINE)

	var hues: Array[Color] = [Color("#5f6f7a"), Color("#6d6457"), Color("#5e6b5e")]
	var stone: Color = hues[posmod(seed_value, 3)]
	var tweak := RootArt.noise(seed_value, 40) * 0.05
	stone = stone.lightened(tweak) if tweak > 0.0 else stone.darkened(-tweak)

	# Four lit facets from the centre: upper left catches light, lower right falls into shade.
	var groups := 4
	for group in range(groups):
		var start_k := group * sides / groups
		var end_k := (group + 1) * sides / groups
		var mid_angle := TAU * float(start_k + end_k) * 0.5 / float(sides)
		var light := Vector2.RIGHT.rotated(mid_angle).dot(LIGHT_DIR)
		var facet_colour := stone.lightened(0.16 * light) if light > 0.0 else stone.darkened(-0.2 * light)
		for k in range(start_k, end_k):
			batch.tri(center, body[k % sides], body[(k + 1) % sides], facet_colour)
	batch.flush(canvas)

	canvas.draw_polyline(_closed(body), OUTLINE, 2.0, true)
	for crack in range(2):
		var dir := Vector2.RIGHT.rotated(RootArt.noise(seed_value, 50 + crack) * PI + float(crack) * 2.2)
		canvas.draw_polyline(PackedVector2Array([
			center + dir * radius * 0.2,
			center + dir * radius * 0.5 + dir.orthogonal() * radius * 0.1,
			center + dir * radius * 0.78,
		]), stone.darkened(0.45), 1.3, true)

	match posmod(seed_value, 4):
		1:
			var vein := PackedVector2Array([
				center + Vector2(-0.7, 0.35) * radius,
				center + Vector2(0.0, 0.05 + RootArt.noise(seed_value, 80) * 0.05) * radius,
				center + Vector2(0.6, -0.2) * radius,
			])
			canvas.draw_polyline(vein, Color(0.1, 0.12, 0.13, 0.5), 3.0, true)
			canvas.draw_polyline(vein, Color("#e6ecef"), 1.4, true)
		2:
			var spiral := PackedVector2Array()
			for step in range(20):
				var t := float(step) / 19.0
				spiral.append(center + Vector2(0.1, 0.1) * radius + Vector2.RIGHT.rotated(t * TAU * 1.6) * lerpf(1.0, radius * 0.32, t))
			canvas.draw_polyline(spiral, Color(stone.lightened(0.35), 0.9), 1.1, true)

	var detail := Batch.new()
	for speck in range(5):
		var at := center + Vector2(RootArt.noise(seed_value, 60 + speck), RootArt.noise(seed_value, 70 + speck)) * radius * 0.6
		detail.dot(at, 0.9, stone.lightened(0.3) if speck % 2 == 0 else stone.darkened(0.35))
	if posmod(seed_value, 4) == 0:
		_moss_cap(detail, center, radius, seed_value)
	elif posmod(seed_value, 4) == 3:
		for spot in range(5):
			var at := center + Vector2(RootArt.noise(seed_value, 90 + spot), RootArt.noise(seed_value, 100 + spot)) * radius * 0.5
			var colour := Color("#b8b57a", 0.85) if spot % 2 == 0 else Color("#8f9c62", 0.85)
			detail.dot(at, 2.0 + (RootArt.noise(seed_value, 110 + spot) + 1.0) * 0.75, colour)
	detail.flush(canvas)


# Loose airy soil: pale dusty blob, a crumbly border, air pockets and drifting motes.
static func loam(canvas: CanvasItem, center: Vector2, radius: float, seed_value: int, time: float) -> void:
	var edge := _blob(center, radius, seed_value, 14, 0.035)
	var fill := Batch.new()
	fill.fan(center, edge, Color("#6f7a68", 0.62))
	fill.flush(canvas)
	canvas.draw_polyline(_closed(edge), Color("#3b4236", 0.45), 1.2, true)

	var detail := Batch.new()
	for speck in range(24):
		var angle := TAU * float(speck) / 24.0 + RootArt.noise(seed_value, 200 + speck) * 0.05
		var reach := radius * (0.985 + 0.015 * RootArt.noise(seed_value, 300 + speck))
		var colour := Color("#4c5446", 0.6) if speck % 3 != 0 else Color("#9aa592", 0.5)
		detail.dot(center + Vector2.RIGHT.rotated(angle) * reach, 1.0 + (RootArt.noise(seed_value, 400 + speck) + 1.0) * 0.4, colour)

	var pockets := 7 + int((RootArt.noise(seed_value, 100) + 1.0) * 2.5)
	for pocket in range(pockets):
		var angle := (RootArt.noise(seed_value, 110 + pocket) + 1.0) * PI
		var dist := radius * 0.72 * sqrt((RootArt.noise(seed_value, 130 + pocket) + 1.0) * 0.5)
		var at := center + Vector2.RIGHT.rotated(angle) * dist
		var size := radius * (0.05 + 0.08 * (RootArt.noise(seed_value, 140 + pocket) + 1.0) * 0.5)
		detail.fan(at, _blob(at, size, seed_value * 31 + pocket, 6, 0.12), Color("#2b2e27", 0.7))
		# Lit wedge on the lower right of each hollow.
		detail.tri(at, at + Vector2.RIGHT.rotated(PI * 0.1) * size * 0.95, at + Vector2.RIGHT.rotated(PI * 0.45) * size * 0.95, Color("#a7b09c", 0.45))

	for mote in range(4):
		var rise := fmod(time * 4.0 + float(mote) * 9.0, 16.0)
		var at := center + Vector2(
			RootArt.noise(seed_value, 500 + mote) * radius * 0.6 + sin(time * 0.5 + float(mote)) * 2.0,
			RootArt.noise(seed_value, 510 + mote) * radius * 0.5 - rise
		)
		detail.dot(at, 0.9, Color("#d9d2b8", 0.6 * (1.0 - rise / 16.0)))
	detail.flush(canvas)


# Rich fertile patch: dark base, golden inner glow, bark chips, curled leaves, mushrooms, shoots.
static func mulch(canvas: CanvasItem, center: Vector2, radius: float, seed_value: int, time: float) -> void:
	var batch := Batch.new()
	var edge := _blob(center, radius, seed_value, 14, 0.035)
	batch.fan(center, edge, Color("#4a2f1c", 0.8))
	for ring in range(2):
		var scale := 0.8 - 0.3 * float(ring)
		var glow := PackedVector2Array()
		for point in edge:
			glow.append(center + (point - center) * scale + Vector2(-0.06, -0.08) * radius)
		batch.fan(center + Vector2(-0.06, -0.08) * radius, glow, Color("#c98a3a", 0.09))

	var palette: Array[Color] = [Color("#a86f2e"), Color("#8a4a25"), Color("#b99669"), Color("#6e4424")]
	var chips := 14 + int(radius / 4.0)
	for chip in range(chips):
		var angle := (RootArt.noise(seed_value, 500 + chip) + 1.0) * PI
		var dist := radius * 0.78 * sqrt((RootArt.noise(seed_value, 600 + chip) + 1.0) * 0.5)
		var at := center + Vector2.RIGHT.rotated(angle) * dist
		var dir := Vector2.RIGHT.rotated(RootArt.noise(seed_value, 700 + chip) * PI)
		var length := (4.0 + 1.5 * (RootArt.noise(seed_value, 800 + chip) + 1.0)) * radius / 35.0
		var side := dir.orthogonal() * length * 0.18
		var quad := PackedVector2Array([
			at - dir * length * 0.5 - side,
			at + dir * length * 0.5 - side,
			at + dir * length * 0.5 + side,
			at - dir * length * 0.5 + side,
		])
		batch.fan(at, quad, palette[chip % palette.size()])

	var leaf_colours: Array[Color] = [Color("#b8792f"), Color("#9a4b28"), Color("#c9a67a")]
	var leaves := 3 + int((RootArt.noise(seed_value, 900) + 1.0) * 1.5)
	for leaf_index in range(leaves):
		var at := center + Vector2.RIGHT.rotated((RootArt.noise(seed_value, 910 + leaf_index) + 1.0) * PI) * radius * 0.6 * sqrt((RootArt.noise(seed_value, 920 + leaf_index) + 1.0) * 0.5)
		var dir := Vector2.RIGHT.rotated(RootArt.noise(seed_value, 930 + leaf_index) * PI)
		var side := dir.orthogonal()
		var length := (5.0 + 2.0 * (RootArt.noise(seed_value, 940 + leaf_index) + 1.0)) * radius / 35.0
		var width := length * 0.3
		var curled := PackedVector2Array([
			at - dir * length * 0.5,
			at - dir * length * 0.1 + side * width,
			at + dir * length * 0.35 + side * width * 0.7,
			at + dir * length * 0.5,
			at + dir * length * 0.2 - side * width * 0.6,
			at - dir * length * 0.3 - side * width * 0.4,
		])
		batch.poly(curled, leaf_colours[leaf_index % leaf_colours.size()])

	var shrooms := 1 + int((RootArt.noise(seed_value, 1000) + 1.0) * 1.5)
	for shroom in range(shrooms):
		var at := center + Vector2(RootArt.noise(seed_value, 1010 + shroom), RootArt.noise(seed_value, 1020 + shroom)) * radius * 0.45
		batch.tri(at + Vector2(-0.8, 0.0), at + Vector2(0.8, 0.0), at + Vector2(0.8, -2.5), Color("#e9dcc0"))
		batch.tri(at + Vector2(-0.8, 0.0), at + Vector2(0.8, -2.5), at + Vector2(-0.8, -2.5), Color("#e9dcc0"))
		var cap := PackedVector2Array()
		for step in range(7):
			var a := PI + PI * float(step) / 6.0
			cap.append(at + Vector2.RIGHT.rotated(a) * 2.6 + Vector2(0.0, -2.5))
		batch.fan(at + Vector2(0.0, -2.5), cap, Color("#efe3c4"))

	for shoot in range(2):
		var at := center + Vector2(RootArt.noise(seed_value, 1030 + shoot), RootArt.noise(seed_value, 1040 + shoot)) * radius * 0.5
		var height := 5.0 + 2.0 * float(shoot)
		var sway := sin(time * 0.7 + float(shoot) * 2.1) * 1.2
		var tip := at + Vector2(sway, -height)
		batch.path(PackedVector2Array([at, at + Vector2(sway * 0.4, -height * 0.5), tip]), 1.4, RootArt.SPROUT.darkened(0.1))
		_leaf(batch, tip, -0.8 if shoot == 0 else -2.3, RootArt.SPROUT)
	batch.flush(canvas)


# ---- helpers ----------------------------------------------------------------

static func _wave(x: float, base: float, phase: float) -> float:
	return base + sin(x / 230.0 + phase) * 10.0 + sin(x / 97.0 + phase * 1.7) * 6.0 + sin(x / 41.0 + phase * 0.6) * 3.5


static func _boundary_line(xs: PackedFloat32Array, offset: Vector2, base: float, phase: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	for sample in xs:
		line.append(Vector2(sample + offset.x, _wave(sample, base, phase) + offset.y))
	return line


static func _layer_for(depth: float) -> int:
	if depth >= CLAY_BOTTOM:
		return 3
	if depth >= SUBSOIL_BOTTOM:
		return 2
	if depth >= TOPSOIL_BOTTOM:
		return 1
	return 0


static func _underground(point: Vector2, soil_line: float) -> bool:
	return point.y > surface_y(point.x, soil_line) + 3.0


# Stable per-cell random in 0..1, so details never shimmer between frames.
static func _roll(cx: int, cy: int, salt: int, index: int) -> float:
	return (RootArt.noise(cx * 7919 + cy * 104729 + salt * 131, index) + 1.0) * 0.5


static func _cell_detail(batch: Batch, offset: Vector2, cx: int, cy: int, origin: Vector2, layer: int, soil_line: float) -> void:
	for k in range(PEBBLES_PER_LAYER[layer]):
		if _roll(cx, cy, 1, k) < 0.6:
			continue
		var at := origin + Vector2(3.0 + _roll(cx, cy, 2, k) * 54.0, 3.0 + _roll(cx, cy, 3, k) * 54.0)
		if _underground(at, soil_line):
			_pebble(batch, at + offset, 3.0 + _roll(cx, cy, 4, k) * 4.0, cx * 31 + cy * 17 + k)

	if layer <= 1 and _roll(cx, cy, 14, 0) < 0.5:
		for crumb in range(2):
			var at := origin + Vector2(_roll(cx, cy, 5, crumb) * 60.0, _roll(cx, cy, 6, crumb) * 60.0)
			if _underground(at, soil_line):
				batch.dot(at + offset, 1.0, Color("#56422f") if layer == 0 else Color("#15100b"))

	if layer == 0 and _roll(cx, cy, 7, 0) < 0.3:
		for hair in range(2):
			var at := origin + Vector2(_roll(cx, cy, 7, 1 + hair) * 60.0, _roll(cx, cy, 8, hair) * 60.0)
			var dir := Vector2.RIGHT.rotated(_roll(cx, cy, 9, hair) * TAU)
			batch.line(at + offset, at + offset + dir * 7.0, 0.8, Color("#6b4f35", 0.5))

	if layer >= 1 and layer <= 2 and _roll(cx, cy, 10, 0) < 0.25:
		var start := origin + Vector2(10.0 + _roll(cx, cy, 10, 1) * 40.0, 10.0 + _roll(cx, cy, 10, 2) * 40.0)
		var dir := Vector2.RIGHT.rotated(_roll(cx, cy, 10, 3) * TAU)
		var finish := start + dir * (18.0 + _roll(cx, cy, 10, 4) * 14.0)
		var control := start.lerp(finish, 0.5) + dir.orthogonal() * (_roll(cx, cy, 10, 5) - 0.5) * 8.0
		if _underground(start, soil_line) and _underground(finish, soil_line):
			batch.path(RootArt.curve(start + offset, control + offset, finish + offset, 4), 1.0, Color(0.07, 0.05, 0.04, 0.55))

	if layer <= 2 and _roll(cx, cy, 11, 0) < 0.08:
		var start := origin + Vector2(_roll(cx, cy, 11, 1) * 60.0, _roll(cx, cy, 11, 2) * 60.0)
		var dir := Vector2.RIGHT.rotated(_roll(cx, cy, 11, 3) * TAU)
		var finish := start + dir * 30.0
		var control := start.lerp(finish, 0.5) + dir.orthogonal() * (_roll(cx, cy, 11, 4) - 0.5) * 16.0
		if _underground(start, soil_line):
			batch.path(RootArt.curve(start + offset, control + offset, finish + offset, 6), 1.4, Color("#66503d", 0.45))

	if layer >= 2 and _roll(cx, cy, 12, 0) < 0.07:
		var at := origin + Vector2(12.0 + _roll(cx, cy, 12, 1) * 36.0, 12.0 + _roll(cx, cy, 12, 2) * 36.0)
		if _underground(at, soil_line):
			_fossil(batch, at + offset, mini(2, int(_roll(cx, cy, 12, 3) * 3.0)), cx * 97 + cy)

	if layer == 3 and _roll(cx, cy, 13, 0) < 0.25:
		for glint in range(2):
			var at := origin + Vector2(_roll(cx, cy, 13, 1 + glint) * 60.0, _roll(cx, cy, 13, 3 + glint) * 60.0)
			batch.dot(at + offset, 0.9, Color("#a9c3cf", 0.55))


static func _pebble(batch: Batch, at: Vector2, size: float, seed_value: int) -> void:
	var body := PackedVector2Array()
	var outline := PackedVector2Array()
	for k in range(5):
		var angle := TAU * float(k) / 5.0 + RootArt.noise(seed_value, k) * 0.2
		var radius := size * (0.8 + 0.1 * (RootArt.noise(seed_value, 10 + k) + 1.0))
		body.append(at + Vector2.RIGHT.rotated(angle) * radius)
		outline.append(at + Vector2.RIGHT.rotated(angle) * radius * 1.25)
	batch.fan(at, outline, Color(OUTLINE, 0.7))
	batch.fan(at, body, Color("#5f554a"))
	# Two-tone: a lit upper-left half.
	var lit := PackedVector2Array()
	for point in body:
		if (point - at).dot(LIGHT_DIR) > 0.0:
			lit.append(at + (point - at) * 0.65)
	for k in range(lit.size() - 1):
		batch.tri(at, lit[k], lit[k + 1], Color("#7a6f62"))


static func _fossil(batch: Batch, at: Vector2, kind: int, seed_value: int) -> void:
	var pale := Color("#b9b19a", 0.42)
	var dir := Vector2.RIGHT.rotated(RootArt.noise(seed_value, 1) * PI)
	if kind == 0:
		var spiral := PackedVector2Array()
		for step in range(24):
			var t := float(step) / 23.0
			spiral.append(at + Vector2.RIGHT.rotated(t * TAU * 1.75) * lerpf(1.5, 7.0, t))
		batch.path(spiral, 1.2, pale)
	elif kind == 1:
		batch.line(at - dir * 5.0, at + dir * 5.0, 1.6, pale)
		batch.disc(at - dir * 6.0, 2.0, pale)
		batch.disc(at + dir * 6.0, 2.0, pale)
	else:
		var side := dir.orthogonal()
		var leaf_print := PackedVector2Array([
			at - dir * 7.0,
			at + side * 3.0 - dir,
			at + dir * 7.0,
			at - side * 3.0 - dir,
		])
		batch.path(_closed(leaf_print), 1.0, pale)
		batch.line(at - dir * 6.0, at + dir * 6.0, 0.8, pale)


static func _moss_cap(batch: Batch, center: Vector2, radius: float, seed_value: int) -> void:
	var cap := PackedVector2Array()
	for k in range(7):
		var a := -PI * 0.85 + PI * 0.7 * float(k) / 6.0
		cap.append(center + Vector2.RIGHT.rotated(a) * radius * 0.8)
	for k in range(6, -1, -1):
		var a := -PI * 0.85 + PI * 0.7 * float(k) / 6.0
		cap.append(center + Vector2.RIGHT.rotated(a) * radius * (0.45 + 0.05 * RootArt.noise(seed_value, 120 + k)))
	batch.poly(cap, Color("#4f7a3c"))
	var sheen := PackedVector2Array()
	for k in range(7):
		var a := -PI * 0.8 + PI * 0.6 * float(k) / 6.0
		sheen.append(center + Vector2.RIGHT.rotated(a) * radius * 0.7)
	batch.path(sheen, 2.0, TURF_LIGHT)


static func _tuft(batch: Batch, base: Vector2, slot: int, time: float) -> void:
	var blades := 3 + int(RootArt.noise(19, slot) + 1.0)
	var palette: Array[Color] = [TURF_DARK, TURF_MID, TURF_LIGHT]
	for k in range(blades):
		var height := 6.0 + (RootArt.noise(21 + k, slot) + 1.0) * 5.0
		var lean := RootArt.noise(29 + k, slot) * 0.35
		var sway := sin(time * 0.9 + float(slot) * 1.7 + float(k) * 0.8) * 0.12
		var spread := (float(k) - float(blades - 1) * 0.5) * 1.6
		var tip := base + Vector2(spread + height * (lean + sway), -height)
		batch.tri(base + Vector2(spread - 1.1, 0.5), base + Vector2(spread + 1.1, 0.5), tip, palette[k % palette.size()])


static func _extra(batch: Batch, at: Vector2, slot: int) -> void:
	var kind := int((RootArt.noise(23, slot) + 1.0) * 2.5) % 5
	if kind == 0:
		var stem := at + Vector2(0.0, -7.0)
		batch.line(at, stem, 1.0, TURF_DARK)
		for petal in range(5):
			var angle := TAU * float(petal) / 5.0 - PI * 0.5
			batch.disc(stem + Vector2.RIGHT.rotated(angle) * 2.4, 1.6, Color("#d8c3e0"))
		batch.disc(stem, 1.4, Color("#e7c75a"))
	elif kind == 1:
		var top := at + Vector2(0.0, -5.0)
		batch.line(at, top, 1.0, TURF_DARK)
		for lobe in range(3):
			var angle := -PI * 0.5 + (float(lobe) - 1.0) * 1.0
			batch.disc(top + Vector2.RIGHT.rotated(angle) * 2.0, 2.0, TURF_LIGHT)
	elif kind == 2:
		batch.poly(PackedVector2Array([at + Vector2(-1.0, 0.0), at + Vector2(1.0, 0.0), at + Vector2(1.0, -4.0), at + Vector2(-1.0, -4.0)]), Color("#d9ccb0"))
		var cap := PackedVector2Array()
		for step in range(7):
			var a := PI + PI * float(step) / 6.0
			cap.append(at + Vector2(0.0, -4.0) + Vector2.RIGHT.rotated(a) * 3.5)
		batch.fan(at + Vector2(0.0, -4.0), cap, Color("#9c4a3c"))
		batch.disc(at + Vector2(-1.5, -5.0), 0.7, Color("#efe6d0"))
		batch.disc(at + Vector2(1.2, -6.2), 0.7, Color("#efe6d0"))
	elif kind == 3:
		_pebble(batch, at + Vector2(0.0, -1.5), 2.5, slot)
	else:
		_leaf(batch, at + Vector2(0.0, -0.5), -0.25 + RootArt.noise(31, slot) * 0.3, RootArt.SPROUT)


# Same silhouette as RootArt.leaf, but batched.
static func _leaf(batch: Batch, stem: Vector2, angle: float, colour: Color) -> void:
	var along := Vector2.RIGHT.rotated(angle)
	var side := along.orthogonal() * 3.0
	batch.fan(stem + along * 4.0, PackedVector2Array([stem, stem + along * 4.0 + side, stem + along * 9.0, stem + along * 4.0 - side]), colour)
	batch.line(stem, stem + along * 7.0, 1.0, colour.darkened(0.35))


static func _blob(center: Vector2, radius: float, seed_value: int, count: int, wobble: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for k in range(count):
		var angle := TAU * float(k) / float(count) + RootArt.noise(seed_value, 20 + k) * 0.1
		var reach := radius * (1.0 + wobble * RootArt.noise(seed_value, 40 + k))
		points.append(center + Vector2.RIGHT.rotated(angle) * reach)
	return points


static func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var loop := points.duplicate()
	loop.append(points[0])
	return loop
