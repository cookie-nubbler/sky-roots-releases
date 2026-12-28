extends RefCounted

# Seven special root pieces, each recognisable by silhouette before colour.
# Shapes use fixed numbers plus RootArt.noise, so they never jitter between frames.

const RootArt := preload("res://scripts/root_art.gd")
const GOLD := Color("#f0cf6a")
const FROST := Color("#e6f0ff")
const TWINE := Color("#d9b56a")
static var NODULE_OFFSETS := PackedVector2Array([
	Vector2(-10, 1), Vector2(-6, -3), Vector2(1, -6), Vector2(7, -2),
	Vector2(-3, 4), Vector2(5, 4), Vector2(0, 0.5),
])
static var NODULE_RADII := PackedFloat32Array([3.8, 5.2, 4.8, 5.4, 5.0, 4.6, 4.4])
static var THORN_TIPS := PackedVector2Array([Vector2(33, -15), Vector2(73, -13), Vector2(25, 13), Vector2(68, 13)])
static var THORN_SMALL_X := PackedFloat32Array([12.0, 50.0, 88.0, 98.0])
static var THORN_SMALL_SIDE := PackedFloat32Array([-1.0, 1.0, -1.0, 1.0])
static var TUBER_EYES := PackedVector2Array([Vector2(43, -6), Vector2(56, 4), Vector2(63, -4)])
static var TUBER_DIMPLES := PackedVector2Array([Vector2(50, 8), Vector2(31, -9), Vector2(75, 3)])
static var TUBER_SHIMMER := PackedVector2Array([Vector2(44, -1), Vector2(58, 2), Vector2(50, -10)])


static func draw(canvas: CanvasItem, part_id: String, to_canvas: Transform2D, color: Color, seed_value: int, time: float) -> void:
	canvas.draw_set_transform_matrix(to_canvas)
	match part_id:
		"nodule":
			_nodule(canvas, color, seed_value, time)
		"graft":
			_graft(canvas, color, seed_value)
		"mycelium":
			_mycelium(canvas, color, seed_value, time)
		"thorn":
			_thorn(canvas, color, seed_value)
		"sponge":
			_sponge(canvas, color, seed_value, time)
		"tuber":
			_tuber(canvas, color, seed_value, time)
		"sleeper":
			_sleeper(canvas, color, seed_value, time)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


# A colour pulled toward target. alpha is absolute: callers pass color.a times their own factor.
static func _tone(source: Color, target: Color, amount: float, alpha: float) -> Color:
	var mixed := source.lerp(target, amount)
	return Color(mixed.r, mixed.g, mixed.b, alpha)


static func _line(canvas: CanvasItem, points: PackedVector2Array, width: float, tint: Color) -> void:
	if points.size() >= 2:
		canvas.draw_polyline(points, tint, width, true)


static func _samples(from: float, to: float, step: float) -> PackedFloat32Array:
	var xs := PackedFloat32Array()
	var count := int(ceil((to - from) / step))
	for index in range(count + 1):
		xs.append(minf(from + index * step, to))
	return xs


# Closed outline: the top edge left to right, then the bottom edge right to left.
static func _ring(top_x: PackedFloat32Array, top_h: PackedFloat32Array, bottom_x: PackedFloat32Array, bottom_h: PackedFloat32Array, grow: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(top_x.size()):
		points.append(Vector2(top_x[index], -(top_h[index] + grow)))
	for index in range(bottom_x.size() - 1, -1, -1):
		points.append(Vector2(bottom_x[index], bottom_h[index] + grow))
	return points


# Irregular ellipse, so lumps never read as perfect circles.
static func _blob(centre: Vector2, rx: float, ry: float, count: int, seed_value: int, wobble: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(count):
		var angle := TAU * index / count
		var pull := 1.0 + RootArt.noise(seed_value, index) * wobble
		points.append(centre + Vector2(cos(angle) * rx, sin(angle) * ry) * pull)
	return points


# Knobbly collar at the origin. Drawn last so it covers the port end of the piece before.
static func _collar(canvas: CanvasItem, wood: Color, dark: Color, seed_value: int) -> void:
	canvas.draw_circle(Vector2.ZERO, 6.6, dark)
	canvas.draw_circle(Vector2.ZERO, 5.2, wood)
	for index in range(3):
		var spot := Vector2.RIGHT.rotated(TAU * index / 3.0 + 0.4 + RootArt.noise(seed_value, index) * 0.3) * 4.4
		canvas.draw_circle(spot, 2.4, dark)


# Shared body shading: light upper half, dark lower half.
static func _body_fill(canvas: CanvasItem, xs: PackedFloat32Array, halves: PackedFloat32Array, color: Color) -> void:
	var upper := PackedVector2Array()
	var middle := PackedVector2Array()
	var lower := PackedVector2Array()
	for index in range(xs.size()):
		upper.append(Vector2(xs[index], -halves[index]))
		middle.append(Vector2(xs[index], 0.0))
		lower.append(Vector2(xs[index], halves[index]))
	RootArt.strip(canvas, upper, middle, color.lightened(0.15), color)
	RootArt.strip(canvas, middle, lower, color, color.darkened(0.35))


# Nodule: a short stalk ending in a raspberry of pulsing pink lumps.
static func _nodule(canvas: CanvasItem, color: Color, seed_value: int, time: float) -> void:
	var alpha := color.a
	var dark := Color(RootArt.BARK_DARK, alpha)
	var centre := Vector2(34, 0)
	RootArt.limb(canvas, PackedVector2Array([Vector2(0, 0), Vector2(8, 0.6), Vector2(16, 0)]), 6.0, 6.0, _tone(color, RootArt.BARK, 0.25, alpha))
	canvas.draw_colored_polygon(_blob(centre, 15.5, 14.5, 18, seed_value, 0.05), dark)
	canvas.draw_colored_polygon(_blob(centre, 14.0, 13.0, 18, seed_value, 0.05), _tone(color, RootArt.BARK_DARK, 0.55, alpha))
	for index in range(NODULE_OFFSETS.size()):
		var at := centre + NODULE_OFFSETS[index]
		var radius := NODULE_RADII[index] * (1.0 + 0.05 * sin(time * 1.6 + index * 1.1))
		canvas.draw_circle(at, radius + 1.2, dark)
		canvas.draw_circle(at, radius, color.darkened(0.12))
		canvas.draw_circle(at + Vector2(-0.3, -0.35) * radius, radius * 0.62, color.lightened(0.22))
	_collar(canvas, _tone(color, RootArt.BARK, 0.25, alpha), dark, seed_value)


static func _graft_edge(xs: PackedFloat32Array, seed_value: int) -> PackedFloat32Array:
	var halves := PackedFloat32Array()
	for x in xs:
		var swell := 5.0
		if x > 80.0 and x <= 92.0:
			swell = lerpf(5.0, 10.0, (x - 80.0) / 12.0)
		elif x > 92.0:
			swell = lerpf(10.0, 4.0, (x - 92.0) / 12.0)
		halves.append(swell + RootArt.noise(seed_value, int(x)) * 0.3)
	return halves


# Graft: a blue-grey stem and a brown stem spliced on a slant, bound with twine.
static func _graft(canvas: CanvasItem, color: Color, seed_value: int) -> void:
	var alpha := color.a
	var dark := Color(RootArt.BARK_DARK, alpha)
	var blue := _tone(color, RootArt.BARK, 0.08, alpha)
	var whole := _samples(0.0, 104.0, 2.0)
	var edge := _graft_edge(whole, seed_value)
	canvas.draw_colored_polygon(_ring(whole, edge, whole, edge, 1.6), dark)
	var left_top := _samples(0.0, 38.0, 2.0)
	var left_bottom := _samples(0.0, 42.0, 2.0)
	var right_top := _samples(38.0, 104.0, 2.0)
	var right_bottom := _samples(42.0, 104.0, 2.0)
	canvas.draw_colored_polygon(_ring(left_top, _graft_edge(left_top, seed_value), left_bottom, _graft_edge(left_bottom, seed_value), 0.0), blue)
	canvas.draw_colored_polygon(_ring(right_top, _graft_edge(right_top, seed_value), right_bottom, _graft_edge(right_bottom, seed_value), 0.0), Color(RootArt.BARK, alpha))
	var cut := _graft_edge(PackedFloat32Array([38.0, 42.0]), seed_value)
	_line(canvas, PackedVector2Array([Vector2(38, -cut[0]), Vector2(42, cut[1])]), 1.4, dark)
	var sheen := PackedVector2Array()
	for index in range(2, 38):
		sheen.append(Vector2(whole[index], -edge[index] * 0.45))
	_line(canvas, sheen, 1.2, Color(blue.lightened(0.35), alpha * 0.6))
	for wrap_x in [33.0, 38.0, 43.0, 48.0]:
		_line(canvas, PackedVector2Array([Vector2(wrap_x - 2.4, -6.9), Vector2(wrap_x + 2.4, 6.9)]), 1.8, Color(TWINE, alpha))
	var knot := Vector2(49.0, -6.0)
	canvas.draw_circle(knot, 3.4, dark)
	canvas.draw_circle(knot, 2.2, Color(TWINE, alpha))
	_line(canvas, PackedVector2Array([knot, knot + Vector2(3.5, 5.0)]), 1.3, Color(TWINE, alpha))
	_line(canvas, PackedVector2Array([knot + Vector2(1.0, 1.0), knot + Vector2(6.0, 2.0)]), 1.3, Color(TWINE, alpha))
	_line(canvas, PackedVector2Array([Vector2(84, 0), Vector2(98, -1.8)]), 1.4, dark)
	_line(canvas, PackedVector2Array([Vector2(84, 0), Vector2(98, 1.8)]), 1.4, dark)
	_collar(canvas, _tone(color, RootArt.BARK, 0.25, alpha), dark, seed_value)


static func _thread_y(x: float, lane: int, seed_value: int) -> float:
	var envelope := clampf(x / 10.0, 0.0, 1.0) * clampf((150.0 - x) / 10.0, 0.0, 1.0)
	var phase := lane * 1.3 + RootArt.noise(seed_value, lane) * 0.6
	var weave := sin(x * 0.07 + phase) * (2.2 + 0.6 * (lane % 2)) + cos(x * 0.031 - lane * 0.7) * 1.2
	return weave * envelope


# Mycelium: pale threads weaving over a faint line, with light running along them.
static func _mycelium(canvas: CanvasItem, color: Color, seed_value: int, time: float) -> void:
	var alpha := color.a
	var dark := Color(RootArt.BARK_DARK, alpha)
	var pulse_x := fposmod(time * 22.0, 150.0)
	var threads: Array[PackedVector2Array] = []
	for lane in range(4):
		var points := PackedVector2Array()
		for step in range(31):
			var x := step * 5.0
			points.append(Vector2(x, _thread_y(x, lane, seed_value)))
		threads.append(points)
	for thread in threads:
		canvas.draw_polyline(thread, Color(dark, alpha * 0.5), 2.4, true)
		canvas.draw_polyline(thread, color, 1.0, true)
	for thread in threads:
		var lit := PackedVector2Array()
		for point in thread:
			if absf(point.x - pulse_x) < 24.0:
				lit.append(point)
		_line(canvas, lit, 1.8, Color(color.lightened(0.35), alpha))
	for index in range(4):
		var base_x := 12.0 + index * 23.0 + RootArt.noise(seed_value, index + 11) * 4.0
		var base := Vector2(base_x, _thread_y(base_x, index % 5, seed_value))
		var side := 1.0 if index % 2 == 0 else -1.0
		var reach := 6.5 + RootArt.noise(seed_value, index + 23) * 1.5
		_line(canvas, PackedVector2Array([base, base + Vector2(2.5, side * reach * 0.5), base + Vector2(4.5, side * reach)]), 0.8, Color(color, alpha * 0.7))
	for node_x in [22.0, 64.0, 106.0, 136.0]:
		var at := Vector2(node_x, _thread_y(node_x, 2, seed_value))
		var glow := clampf(1.0 - absf(node_x - pulse_x) / 30.0, 0.0, 1.0)
		canvas.draw_circle(at, 3.2, Color(GOLD, alpha * (0.12 + 0.3 * glow)))
		canvas.draw_circle(at, 1.3, Color(color.lightened(0.2), alpha * (0.7 + 0.3 * glow)))
	for cap_x in [56.0, 118.0]:
		var base_y := _thread_y(cap_x, 1, seed_value)
		_line(canvas, PackedVector2Array([Vector2(cap_x, base_y), Vector2(cap_x + 0.4, base_y - 4.5)]), 1.1, color)
		canvas.draw_circle(Vector2(cap_x + 0.4, base_y - 5.4), 2.5, dark)
		canvas.draw_circle(Vector2(cap_x + 0.4, base_y - 5.6), 1.8, _tone(color, RootArt.BARK, 0.45, alpha))
	_collar(canvas, _tone(color, RootArt.BARK, 0.08, alpha), dark, seed_value)


# Thorn: a dark wine bramble cane with hooked spikes and tiny ones between.
static func _thorn(canvas: CanvasItem, color: Color, seed_value: int) -> void:
	var alpha := color.a
	var dark := Color(RootArt.BARK_DARK, alpha)
	var wine := _tone(color, RootArt.BARK_DARK, 0.22, alpha)
	var stem := PackedVector2Array()
	for index in range(23):
		var x := index * 5.0
		stem.append(Vector2(x, sin(x * 0.09 + seed_value % 5) * 0.9))
	RootArt.limb(canvas, stem, 10.0, 10.0, wine)
	var sheen := PackedVector2Array()
	for index in range(2, 21):
		sheen.append(stem[index] + Vector2(0, -2.2))
	_line(canvas, sheen, 1.4, Color(wine.lightened(0.35), alpha * 0.6))
	for tip in THORN_TIPS:
		var side := signf(tip.y)
		var base := Vector2(tip.x - 5.0, side * 2.5)
		var hook := RootArt.curve(base, Vector2(tip.x - 7.0, tip.y * 0.6), tip, 8)
		var widths := PackedFloat32Array()
		var outer := PackedFloat32Array()
		for step in range(hook.size()):
			var width := lerpf(12.0, 1.2, pow(float(step) / (hook.size() - 1), 0.75))
			widths.append(width)
			outer.append(width + 3.0)
		RootArt.ribbon(canvas, hook, outer, dark, dark)
		RootArt.ribbon(canvas, hook, widths, Color(wine.lightened(0.45), alpha), Color(wine.lightened(0.05), alpha))
		RootArt.ribbon(canvas, hook.slice(5), widths.slice(5), Color(1.0, 0.94, 0.86, alpha), Color(0.93, 0.78, 0.72, alpha))
	for small in range(THORN_SMALL_X.size()):
		var at_x := THORN_SMALL_X[small]
		var side := THORN_SMALL_SIDE[small]
		var spike := RootArt.curve(Vector2(at_x, side * 3.0), Vector2(at_x + 0.5, side * 5.5), Vector2(at_x + 2.0, side * 8.5), 4)
		var spike_widths := PackedFloat32Array()
		for step in range(spike.size()):
			var spike_width := lerpf(2.6, 0.4, float(step) / (spike.size() - 1))
			spike_widths.append(spike_width)
		RootArt.ribbon(canvas, spike, spike_widths, Color(wine.lightened(0.15), alpha), dark)
	_collar(canvas, wine, dark, seed_value)


static func _sponge_half(x: float) -> float:
	var lumps := 5.0 + 8.0 * exp(-pow((x - 20.0) / 7.0, 2.0)) + 8.0 * exp(-pow((x - 56.0) / 8.0, 2.0)) + 7.0 * exp(-pow((x - 76.0) / 6.5, 2.0))
	return lumps * (1.0 - 0.2 * smoothstep(84.0, 96.0, x))


static func _sponge_edge(xs: PackedFloat32Array, seed_value: int) -> PackedFloat32Array:
	var halves := PackedFloat32Array()
	for index in range(xs.size()):
		var scallop := absf(sin(xs[index] * 0.5 + RootArt.noise(seed_value, index) * 0.6)) * 0.9
		halves.append(_sponge_half(xs[index]) + scallop + RootArt.noise(seed_value, index + 7) * 0.4)
	return halves


# Sponge: a lumpy teal body full of holes, with bubbles drifting off the top.
static func _sponge(canvas: CanvasItem, color: Color, seed_value: int, time: float) -> void:
	var alpha := color.a
	var dark := Color(RootArt.BARK_DARK, alpha)
	var xs := _samples(0.0, 96.0, 2.0)
	var halves := _sponge_edge(xs, seed_value)
	canvas.draw_colored_polygon(_ring(xs, halves, xs, halves, 1.6), dark)
	_body_fill(canvas, xs, halves, color)
	for index in range(12):
		var hole_x := 8.0 + index * 7.6 + RootArt.noise(seed_value, index) * 0.9
		if hole_x > 90.0:
			continue
		var row := -1.0 if index % 2 == 0 else 1.0
		var hole_y := row * _sponge_half(hole_x) * (0.35 + 0.1 * (RootArt.noise(seed_value, index + 40) + 1.0))
		var hole_r := 1.1 + 0.9 * (RootArt.noise(seed_value, index + 90) + 1.0)
		if index % 5 == 0:
			hole_r += 0.9
		var hole := Vector2(hole_x, hole_y)
		canvas.draw_circle(hole, hole_r + 0.7, Color(color.lightened(0.35), alpha * 0.85))
		canvas.draw_circle(hole + Vector2(0.3, 0.4), hole_r * 0.8, _tone(color, RootArt.BARK_DARK, 0.72, alpha * 0.95))
	for index in range(3):
		var drift := fposmod(time * 0.06 + index * 0.33, 1.0)
		var bubble_x := 70.0 + index * 9.0 + sin(time * 0.5 + index) * 1.2
		var bubble := Vector2(bubble_x, -_sponge_half(bubble_x) - 2.0 - drift * 9.0)
		canvas.draw_arc(bubble, 1.6, 0.0, TAU, 10, Color(color.lightened(0.4), alpha * 0.8 * (1.0 - drift)), 0.9)
	_collar(canvas, _tone(color, RootArt.BARK, 0.25, alpha), dark, seed_value)


static func _tuber_reach(x: float) -> float:
	return 4.0 + 16.0 * smoothstep(18.0, 38.0, x) * (1.0 - smoothstep(58.0, 90.0, x))


# Tuber: a plump purple yam with eyes, dimples, sprouts, hairs and stored gold inside.
static func _tuber(canvas: CanvasItem, color: Color, seed_value: int, time: float) -> void:
	var alpha := color.a
	var dark := Color(RootArt.BARK_DARK, alpha)
	var xs := _samples(0.0, 92.0, 2.0)
	var halves := PackedFloat32Array()
	for index in range(xs.size()):
		halves.append(_tuber_reach(xs[index]) + RootArt.noise(seed_value, index) * 0.9)
	canvas.draw_colored_polygon(_ring(xs, halves, xs, halves, 1.6), dark)
	_body_fill(canvas, xs, halves, color)
	for index in range(6):
		var spot_x := 24.0 + index * 10.5 + RootArt.noise(seed_value, index + 30) * 2.0
		var spot_y := RootArt.noise(seed_value, index + 60) * (_tuber_reach(spot_x) - 5.0) * 0.7
		var spot_r := 1.8 + (RootArt.noise(seed_value, index + 80) + 1.0) * 0.9
		var spot_tint := color.darkened(0.3) if index % 2 == 0 else color.lightened(0.3)
		canvas.draw_circle(Vector2(spot_x, spot_y), spot_r, Color(spot_tint, alpha * 0.4))
	for index in range(2):
		var glow := 0.5 + 0.5 * sin(time * 1.1 + index * 2.1)
		canvas.draw_circle(TUBER_SHIMMER[index], 4.5 + index * 0.3, Color(GOLD, alpha * (0.1 + 0.14 * glow)))
	for eye in TUBER_EYES:
		canvas.draw_circle(eye, 2.3, Color(RootArt.BARK_DARK, alpha * 0.9))
		canvas.draw_circle(eye + Vector2(0.5, -0.6), 0.7, Color(1.0, 0.97, 0.85, alpha * 0.9))
	for dimple in TUBER_DIMPLES:
		canvas.draw_circle(dimple, 1.7, Color(color.darkened(0.45), alpha * 0.8))
	var sprout := Vector2(34, -_tuber_reach(34.0))
	_line(canvas, PackedVector2Array([sprout, sprout + Vector2(1.5, -6.0)]), 1.2, Color(RootArt.SPROUT.darkened(0.35), alpha))
	RootArt.leaf(canvas, sprout + Vector2(1.5, -6.0), -1.2, alpha * 0.95)
	var second := Vector2(66, _tuber_reach(66.0))
	_line(canvas, PackedVector2Array([second, second + Vector2(2.5, 5.5)]), 1.2, Color(RootArt.SPROUT.darkened(0.35), alpha))
	RootArt.leaf(canvas, second + Vector2(2.5, 5.5), 0.5, alpha * 0.95)
	for index in range(10):
		var hair_x := 14.0 + index * 8.5
		var side := 1.0 if index % 2 == 0 else -1.0
		var root := Vector2(hair_x, side * _tuber_reach(hair_x))
		var lean := Vector2(0.4 + RootArt.noise(seed_value, index + 20) * 0.3, side).normalized()
		var hair_tip := root + lean * 4.0
		_line(canvas, PackedVector2Array([root, hair_tip, hair_tip + lean.rotated(0.6) * 3.0]), 0.9, Color(RootArt.BARK_DARK, alpha * 0.85))
	_collar(canvas, _tone(color, RootArt.BARK, 0.25, alpha), dark, seed_value)


# Sleeper: a frosty stem ending in a closed, breathing bud with a sleepy lash-fringed lid.
static func _sleeper(canvas: CanvasItem, color: Color, seed_value: int, time: float) -> void:
	var alpha := color.a
	var dark := Color(RootArt.BARK_DARK, alpha)
	var stem_color := _tone(color, RootArt.BARK, 0.15, alpha)
	var frost := Color(FROST, alpha * 0.6)
	var stem := PackedVector2Array()
	for index in range(19):
		stem.append(Vector2(index * 5.0, 0.0))
	RootArt.limb(canvas, stem, 8.0, 8.0, stem_color)
	_line(canvas, PackedVector2Array([Vector2(6, -1.7), Vector2(26, -1.9), Vector2(46, -1.6)]), 1.0, frost)
	_line(canvas, PackedVector2Array([Vector2(80, -1.6), Vector2(88, -1.4)]), 1.0, frost)
	var centre := Vector2(67, 0)
	var breath := 1.0 + 0.035 * sin(time * 1.2)
	var reach_x := 7.5 * breath
	var reach_y := 11.0 * breath
	canvas.draw_colored_polygon(_blob(centre, reach_x + 1.6, reach_y + 1.6, 14, seed_value, 0.04), dark)
	canvas.draw_colored_polygon(_blob(centre, reach_x, reach_y, 14, seed_value, 0.04), color.darkened(0.2))
	for plate in range(3):
		var plate_x := 62.0 + plate * 4.2
		var span := reach_y * 0.9 * sqrt(maxf(0.0, 1.0 - pow((plate_x - centre.x) / reach_x, 2.0)))
		var arc := RootArt.curve(Vector2(plate_x, -span), Vector2(plate_x + 5.0 * breath, 0.0), Vector2(plate_x, span), 10)
		canvas.draw_colored_polygon(arc, _tone(color, FROST, 0.08 + 0.1 * plate, alpha * 0.9))
		_line(canvas, arc, 1.6, dark)
		_line(canvas, arc, 0.8, Color(FROST, alpha * 0.5))
	var lid := RootArt.curve(centre + Vector2(-6.2, -1.0), centre + Vector2(0.0, 4.8), centre + Vector2(6.2, -1.0), 8)
	_line(canvas, lid, 1.8, dark)
	for index in [2, 4, 6]:
		canvas.draw_line(lid[index], lid[index] + Vector2(-0.6, 2.6), dark, 0.9)
	var drift := fposmod(time * 0.12, 1.0)
	var curl := Vector2(81.0 + sin(time * 0.6) * 1.6, -15.0 - drift * 6.0)
	var fade := minf(1.0, drift * 4.0) * (1.0 - drift)
	_line(canvas, PackedVector2Array([curl, curl + Vector2(3, 0), curl + Vector2(0, 2.6), curl + Vector2(3, 2.6)]), 1.0, Color(FROST, alpha * 0.8 * fade))
	_collar(canvas, stem_color, dark, seed_value)
