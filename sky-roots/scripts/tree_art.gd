extends RefCounted

# Drawing for the upgrade tree in the lobby: branches, trunk, leaves and markers.
# Everything is seeded by value so shapes stay still between frames; only sways use time.
# Never touches the transform: the caller's zoom applies to everything drawn here.
# look holds the colours and foliage kind of the tree being grown. The caller sets it before drawing.

const RootArt := preload("res://scripts/root_art.gd")
const TreeTypes := preload("res://scripts/tree_types.gd")

const OUTLINE := Color("#08110f")
const CREAM := Color("#fff1bc")
const AMBER := Color("#f0c879")
const FLOWER_CENTRE := Color("#f2c55c")
const LEAVES_PER_SPRAY := 7
const BUD_LOCKED := Color("#5a4632")
const TRUNK_WIDTHS := [11.0, 15.0, 19.0, 24.0, 29.0, 34.0, 39.0]
# Strands stop here, just above the ground line at y 300.
const STRAND_FLOOR := 286.0

# The colours and foliage kind of the tree being drawn. Starts as the oak; the caller swaps it.
static var look: Dictionary = TreeTypes.TREES["oak"]["look"]


# The branch's curve: sags outward, then turns up, with a small sideways nudge.
# The sag is capped so the branch never strays far from its straight line.
static func branch_path(start: Vector2, end: Vector2, seed_value: int) -> PackedVector2Array:
	var length := start.distance_to(end)
	var side := (end - start).orthogonal().normalized() if length > 0.0 else Vector2.RIGHT
	var sag := minf(length * 0.12, 18.0)
	var control := start.lerp(end, 0.5) + Vector2(0.0, sag) + side * RootArt.noise(seed_value, 1) * 2.0
	var path := RootArt.wobble(RootArt.curve(start, control, end, 10), seed_value, 1.5)
	# Wobble and float rounding must not move the joints.
	path[0] = start
	path[path.size() - 1] = end
	return path


static func branch(
	canvas: CanvasItem, start: Vector2, end: Vector2,
	start_width: float, end_width: float, grow: float, seed_value: int
) -> void:
	if grow <= 0.02:
		return
	var full := branch_path(start, end, seed_value)
	var path := full if grow >= 1.0 else _cut(full, grow)
	var count := path.size()
	var width_end := lerpf(start_width, end_width, clampf(grow, 0.0, 1.0))
	var widths := PackedFloat32Array()
	for index in range(count):
		widths.append(lerpf(start_width, width_end, float(index) / (count - 1)))
	RootArt.limb(canvas, path, start_width, width_end, look["bark"], 2.0 if start_width > 8.0 else 1.5)
	if start_width > 8.0:
		if look.get("rings", false):
			# Palm bark: curved leaf-scar rings instead of grooves.
			_rings(canvas, path, widths, seed_value)
		elif look["bands"]:
			# Cherry bark: a single groove, with pale lenticels across the rest.
			# Birch passes its dark band colour, so its marks stay dark.
			_grooves(canvas, path, widths, seed_value, 1)
			_lenticels(canvas, path, widths, seed_value + 17, look.get("band_color", look["bark_lit"]))
		else:
			_grooves(canvas, path, widths, seed_value)
	if look.get("thorns", false) and start_width > 3.0:
		_thorns(canvas, path, widths, seed_value)
	if grow >= 1.0 and RootArt.noise(seed_value, 7) > 0.3:
		var at := int(count * 0.5)
		var side := (path[mini(at + 1, count - 1)] - path[maxi(at - 1, 0)]).orthogonal().normalized()
		var knot := path[at] + side * widths[at] * 0.12
		var rx := maxf(2.0, widths[at] * 0.22)
		canvas.draw_colored_polygon(_ellipse(knot, rx + 1.2, rx * 0.75 + 1.0, seed_value, 0.08), Color("#b07c46"))
		canvas.draw_colored_polygon(_ellipse(knot, rx, rx * 0.75, seed_value + 3, 0.1), BARK_DARK_TONE)
	if grow < 1.0:
		# A fresh green tip where the branch is still growing.
		var tip := path[count - 1]
		var heading := (path[count - 1] - path[count - 2]).angle()
		leaf(canvas, tip, heading, 9.0, 0.9)
		canvas.draw_circle(tip, 2.2, look["leaf_young"])


# limbs holds [path, width] for each main branch, so the trunk can flow into them.
static func trunk(canvas: CanvasItem, base: Vector2, top: Vector2, stage: int, seed_value: int, limbs: Array = []) -> void:
	var age := clampi(stage, 0, 6)
	var trunk_scale: float = look.get("trunk_scale", 1.0)
	# The base takes the full extra width; the top takes half, so it still meets the limbs.
	var width_top := trunk_width(age) * lerpf(1.0, trunk_scale, 0.5)
	var width_base := trunk_width(age) * 1.6 * trunk_scale
	var lean := RootArt.noise(seed_value, 2) * 4.0
	var center := RootArt.wobble(
		RootArt.curve(base, base.lerp(top, 0.5) + Vector2(lean, 0.0), top, 12), seed_value, 1.2
	)
	center[0] = base
	center[center.size() - 1] = top
	var sides := PackedVector2Array()
	for index in range(center.size()):
		sides.append((center[mini(index + 1, center.size() - 1)] - center[maxi(index - 1, 0)]).orthogonal().normalized())
	var count := center.size()
	var widths := PackedFloat32Array()
	var outer := PackedFloat32Array()
	for index in range(count):
		var along := float(index) / (count - 1)
		var width := lerpf(width_base, width_top, ease(along, 0.5)) * (1.0 + RootArt.noise(seed_value, 60 + index) * 0.05)
		widths.append(width)
		outer.append(width + 4.0)
	# Each shoulder starts as wide as the trunk, well below the top, and narrows into its limb.
	var split := int(count * 0.45)
	var shoulders: Array = []
	for limb: Array in limbs:
		var limb_path: PackedVector2Array = limb[0]
		var reach := limb_path[mini(4, limb_path.size() - 1)]
		var path := RootArt.curve(center[split], top, reach, 10)
		var narrowing := PackedFloat32Array()
		var rim := PackedFloat32Array()
		for index in range(path.size()):
			var along := float(index) / (path.size() - 1)
			var width := lerpf(widths[split], limb[1], ease(along, 0.55))
			narrowing.append(width)
			rim.append(width + 4.0 * (1.0 - 0.5 * along))
		shoulders.append([path, narrowing, rim])
	# All outlines go down before any bark, so the pieces merge into one shape.
	canvas.draw_circle(top, width_top * 0.42 + 2.0, OUTLINE)
	for shoulder: Array in shoulders:
		RootArt.ribbon(canvas, shoulder[0], shoulder[2], OUTLINE, OUTLINE)
	var body_end := count if shoulders.is_empty() else int(count * 0.75)
	var core := widths.slice(0, body_end)
	if not shoulders.is_empty():
		# Above the split the shoulders carry the shape, so the core shrinks away beneath them.
		for index in range(split, body_end):
			var shrink := lerpf(1.0, 0.4, float(index - split) / (body_end - 1 - split))
			core[index] *= shrink
			outer[index] *= shrink
	RootArt.ribbon(canvas, center.slice(0, body_end), outer.slice(0, body_end), OUTLINE, OUTLINE)
	canvas.draw_circle(top, width_top * 0.42, look["bark"])
	for shoulder: Array in shoulders:
		RootArt.ribbon(canvas, shoulder[0], shoulder[1], look["bark_lit"], look["bark_shade"])
	RootArt.ribbon(canvas, center.slice(0, body_end), core, look["bark_lit"], look["bark_shade"])
	for shoulder: Array in shoulders:
		# Cherry bark keeps at most one groove per shoulder; the lenticels below replace the rest.
		# Palm rings replace the grooves, so there are none there.
		_grooves(canvas, shoulder[0], shoulder[1], seed_value + 5, 0 if look.get("rings", false) else (1 if look["bands"] else 9))

	# Surface roots grip the ground: a few short flares, never dipping more than 6px.
	var root_count := 3 + floori(age / 3.0)
	for root in range(root_count):
		var side := -1.0 if root % 2 == 0 else 1.0
		var reach := width_base * 0.5 * lerpf(0.8, 1.0, age / 6.0) * (1.0 + RootArt.noise(seed_value, 70 + root) * 0.08)
		var start := Vector2(base.x + side * width_base * 0.2, base.y - 2.0)
		var tip := Vector2(base.x + side * reach, base.y + 3.0 + absf(RootArt.noise(seed_value, 80 + root)) * 3.0)
		var control := Vector2(lerpf(start.x, tip.x, 0.5), base.y - 4.0)
		var root_path := RootArt.wobble(RootArt.curve(start, control, tip, 8), seed_value + root * 17, 1.0)
		root_path[0] = start
		root_path[root_path.size() - 1] = tip
		RootArt.limb(canvas, root_path, width_base * 0.2, 1.5, look["bark"], 1.5)

	if look.get("rings", false):
		_rings(canvas, center.slice(0, body_end), core, seed_value)
	# Wavy vertical bark grooves across the trunk. Palm rings take their place.
	var groove_count := 2 + floori(age / 2.0)
	if look["bands"]:
		groove_count = 1
	if look.get("rings", false):
		groove_count = 0
	for groove in range(groove_count):
		var frac := lerpf(-0.36, 0.36, (groove + 0.5) / groove_count)
		var line := PackedVector2Array()
		for index in range(body_end):
			var side := sides[index]
			var offset := widths[index] * frac + sin(float(index) * 0.9 + groove * 2.1) * 1.1
			line.append(center[index] + side * offset)
		canvas.draw_polyline(line, Color(OUTLINE, 0.5), 1.0, true)
	if look["bands"]:
		_lenticels(canvas, center.slice(0, body_end), core, seed_value + 31, look.get("band_color", look["bark_lit"]))
		if look.has("band_color"):
			# Three to five dark diamond scars at seeded places: the black marks of a birch.
			var scars := 3 + absi(seed_value) % 3
			for scar in range(scars):
				var index := clampi(int(body_end * (0.12 + 0.17 * scar) + RootArt.noise(seed_value, 510 + scar) * 2.0), 1, body_end - 2)
				var at := center[index] + sides[index] * widths[index] * RootArt.noise(seed_value, 520 + scar) * 0.3
				var half_height := 3.0 + 1.5 * absf(RootArt.noise(seed_value, 530 + scar))
				var half_width := 1.4 + 0.5 * absf(RootArt.noise(seed_value, 540 + scar))
				var diamond := PackedVector2Array([at + Vector2(0.0, -half_height), at + Vector2(half_width, 0.0), at + Vector2(0.0, half_height), at + Vector2(-half_width, 0.0)])
				canvas.draw_colored_polygon(diamond, BARK_DARK_TONE)

	# Age marks: each appears at its stage.
	if age >= 2:
		var index := int(count * 0.5)
		var side := sides[index]
		var hole := center[index] - side * widths[index] * 0.18
		var rx := widths[index] * 0.1 + 1.5
		canvas.draw_colored_polygon(_ellipse(hole, rx + 1.0, rx * 1.5 + 1.0, 91, 0.08), Color("#5a3a20"))
		canvas.draw_colored_polygon(_ellipse(hole, rx, rx * 1.5, 92, 0.1), BARK_DARK_TONE)
	if age >= 3:
		for patch in range(5):
			var index := 1 + int(patch * 1.3)
			var spread := 0.46 - 0.05 * patch + RootArt.noise(seed_value, 90 + patch) * 0.07
			var at := center[index] + sides[index] * widths[index] * spread
			var size := 6.5 - patch * 0.8
			canvas.draw_colored_polygon(_ellipse(at, size * 0.8, size * 0.62, 100 + patch, 0.25), Color("#456b34"))
			canvas.draw_colored_polygon(_ellipse(at + Vector2(-0.5, -1.0), size * 0.5, size * 0.32, 110 + patch, 0.25), Color("#7fae4a"))
	if age >= 4:
		var mushroom_count := 1 if age == 4 else 2
		for shelf in range(mushroom_count):
			var index := int(count * (0.6 - shelf * 0.18))
			var side := sides[index]
			var at := center[index] + side * widths[index] * 0.42
			canvas.draw_colored_polygon(_ellipse(at + Vector2(2.5, 0.0), 5.0, 3.0, 120 + shelf, 0.1), OUTLINE)
			canvas.draw_colored_polygon(_ellipse(at + Vector2(2.5, -0.4), 4.2, 2.4, 124 + shelf, 0.1), Color("#d8c08c"))
			canvas.draw_line(at + Vector2(0.0, 1.8), at + Vector2(5.0, 1.8), Color("#8a6d42"), 1.0, true)
	if age >= 5:
		var index := int(count * 0.3)
		var side := sides[index]
		var hollow := center[index] - side * widths[index] * 0.2
		canvas.draw_colored_polygon(_ellipse(hollow, 4.4, 3.6, 130, 0.08), OUTLINE)
		canvas.draw_circle(hollow, 6.5, Color(1.0, 0.6, 0.2, 0.18))
		canvas.draw_circle(hollow, 3.4, Color(1.0, 0.62, 0.22, 0.45))
		canvas.draw_circle(hollow, 1.6, Color("#f6c25a"))


static func trunk_width(stage: int) -> float:
	return TRUNK_WIDTHS[clampi(stage, 0, 6)]


# Before anything is bought: a tender shoot that sways a little.
static func sapling(canvas: CanvasItem, base: Vector2, time: float) -> void:
	var bend := sin(time * 0.9) * 2.5
	var tip := base + Vector2(-4.0 + bend, -34.0)
	var control := base + Vector2(4.0 + bend * 0.3, -17.0)
	var stem := RootArt.curve(base, control, tip, 8)
	RootArt.limb(canvas, stem, 3.6, 1.4, Color("#6f9a3e"), 1.0)
	for index in range(3):
		var at := stem[[2, 4, 7][index]]
		var side := -1.0 if index % 2 == 0 else 1.0
		var angle := -PI / 2.0 + side * (0.75 + 0.1 * index) + sin(time * 1.1 + index * 1.3) * 0.08
		leaf(canvas, at, angle, [12.0, 11.0, 8.0][index], 0.8 - 0.1 * index)


# A clickable marker on a branch tip. state: "owned", "available" or "locked".
static func bud(
	canvas: CanvasItem, center: Vector2, radius: float, state: String, hovered: bool, time: float
) -> void:
	if hovered:
		canvas.draw_polyline(_ring(center, radius + 3.5, radius + 3.5, 7, 0.06), CREAM, 2.0, true)
	match state:
		"owned":
			canvas.draw_colored_polygon(_ellipse(center, radius + 1.5, radius * 0.92 + 1.5, 21, 0.07), OUTLINE)
			canvas.draw_colored_polygon(_ellipse(center, radius, radius * 0.92, 21, 0.07), look["bark"])
			for ring in range(2):
				var shrink := 0.66 - ring * 0.24
				canvas.draw_polyline(_ring(center, radius * shrink, radius * shrink * 0.9, 31 + ring, 0.1), Color(OUTLINE, 0.45), 1.0, true)
			canvas.draw_colored_polygon(_ellipse(center + Vector2(-0.5, -0.5), radius * 0.3, radius * 0.27, 41, 0.12), AMBER)
			canvas.draw_circle(center + Vector2(-radius * 0.35, -radius * 0.4), radius * 0.12, Color(1.0, 1.0, 1.0, 0.25))
		"available":
			var pulse := 0.5 + 0.5 * sin(time * 2.4)
			canvas.draw_circle(center, radius * (1.9 + 0.1 * pulse), Color(0.6, 0.9, 0.4, 0.1 + 0.06 * pulse))
			canvas.draw_circle(center, radius * 1.4, Color(0.7, 1.0, 0.5, 0.16 + 0.08 * pulse))
			canvas.draw_colored_polygon(_ellipse(center, radius * 0.95 + 1.5, radius * 1.05 + 1.5, 51, 0.06), OUTLINE)
			canvas.draw_colored_polygon(_ellipse(center, radius * 0.95, radius * 1.05, 51, 0.06), Color("#5f9e3c"))
			# Overlapping scales, outer ones first.
			for scale_index in range(3):
				var angle := -PI / 2.0 + (scale_index - 1) * 0.55
				var scale_color: Color = [Color("#4f8a3a"), Color("#6fae48"), Color("#8cc85a")][scale_index]
				canvas.draw_colored_polygon(_almond(center + Vector2(0.0, radius * 0.3), angle, radius * 1.25, 0.0, 0), scale_color)
			canvas.draw_circle(center + Vector2(-radius * 0.3, -radius * 0.4), radius * 0.12, Color(1.0, 1.0, 0.9, 0.5))
		_:
			var small := radius * 0.7
			canvas.draw_colored_polygon(_ellipse(center, small + 1.5, small * 1.1 + 1.5, 61, 0.1), OUTLINE)
			canvas.draw_colored_polygon(_ellipse(center, small, small * 1.1, 61, 0.1), BUD_LOCKED)
			canvas.draw_polyline(PackedVector2Array([
				center + Vector2(-small * 0.5, -small * 0.1),
				center + Vector2(0.0, small * 0.25),
				center + Vector2(small * 0.5, -small * 0.1),
			]), OUTLINE, 1.0, true)


# A tree leaf: almond outline, midrib, darker lower half. shade 0 is deep green, 1 young yellow-green.
static func leaf(canvas: CanvasItem, stem: Vector2, angle: float, length: float, shade: float) -> void:
	var clamped := clampf(shade, 0.0, 1.0)
	var deep: Color = look["leaf_deep"]
	var mid: Color = look["leaf_mid"]
	var young: Color = look["leaf_young"]
	var body := deep.lerp(mid, clamped * 2.0) if clamped < 0.5 else mid.lerp(young, (clamped - 0.5) * 2.0)
	var along := Vector2.RIGHT.rotated(angle)
	var across := along.orthogonal()
	var half := length * 0.27
	var tip := stem + along * length
	# Two halves share the midrib; the lower one is shaded.
	var upper := PackedVector2Array([stem, stem + along * length * 0.2 + across * half * 0.588, stem + along * length * 0.5 + across * half, stem + along * length * 0.8 + across * half * 0.588, tip])
	var lower := PackedVector2Array([stem, stem + along * length * 0.2 - across * half * 0.588, stem + along * length * 0.5 - across * half, stem + along * length * 0.8 - across * half * 0.588, tip])
	canvas.draw_colored_polygon(upper, body.lightened(0.06))
	canvas.draw_colored_polygon(lower, body.darkened(0.22))
	canvas.draw_line(stem, stem + along * length * 0.92, body.lightened(0.25), 1.0, true)


# Leaf sprays, each on a thin twig, as one batch of triangles, because a full canopy has
# thousands of leaves. The UVs tell the wind shader how loose each corner is and when it moves.
# The foliage kind decides what each spray becomes: leaves, blossom clusters or weeping strands.
static func leaf_sprays(canvas: CanvasItem, sprays: Array[Dictionary]) -> void:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var foliage: String = look["foliage"]
	var twig: Color = look["twig"]
	for spray in sprays:
		var seed_value: int = spray["seed"]
		var size: float = spray["size"]
		var root: Vector2 = spray["root"]
		var angle: float = spray["angle"]
		var center: Vector2 = root.lerp(spray["at"], minf(1.0, size / 12.0))
		if foliage == "strands":
			# Strands hang from the root and have no twig of their own.
			_batch_strands(points, colors, uvs, indices, root, size, seed_value)
			continue
		var across := (center - root).orthogonal().normalized() * 0.8
		var first := points.size()
		points.append_array([root + across, root - across, center])
		colors.append_array([twig, twig, twig])
		uvs.append_array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		indices.append_array([first, first + 1, first + 2])
		if foliage == "blossom":
			_batch_blossom(points, colors, uvs, indices, center, size, seed_value)
			continue
		if foliage == "needles":
			_batch_needles(points, colors, uvs, indices, center, size, seed_value)
			continue
		if foliage == "fronds":
			_batch_fronds(points, colors, uvs, indices, center, size, seed_value, angle)
			continue
		if foliage == "fans":
			_batch_fans(points, colors, uvs, indices, center, size, seed_value, angle)
			continue
		# Back leaves are darker and go first.
		for layer in range(2):
			for index in range(layer, LEAVES_PER_SPRAY, 2):
				var along := float(index) / (LEAVES_PER_SPRAY - 1)
				var fan := lerpf(-1.25, 1.25, along) + RootArt.noise(seed_value, index) * 0.2
				var length := size * (1.0 + 0.2 * RootArt.noise(seed_value, index + 11))
				var shade := (0.12 if layer == 0 else 0.6) + 0.16 * RootArt.noise(seed_value, index + 23)
				var stem := center + Vector2.RIGHT.rotated(angle) * size * 0.3 * along
				_batch_leaf(points, colors, uvs, indices, stem, angle + fan, length, shade, fposmod(seed_value * 0.137 + index * 0.31, 1.0))
	if not points.is_empty():
		RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, points, colors, uvs)


static func _batch_leaf(
	points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, indices: PackedInt32Array,
	stem: Vector2, angle: float, length: float, shade: float, timing: float
) -> void:
	var along := Vector2.RIGHT.rotated(angle) * length
	var across := along.orthogonal() * 0.27
	var deep: Color = look["leaf_deep"]
	var mid: Color = look["leaf_mid"]
	var young: Color = look["leaf_young"]
	var body := deep.lerp(mid, shade * 2.0) if shade < 0.5 else mid.lerp(young, shade * 2.0 - 1.0)
	for side in [1.0, -1.0]:
		var first := points.size()
		points.append_array([stem, stem + along * 0.22 + across * 0.65 * side, stem + along * 0.5 + across * side, stem + along * 0.8 + across * 0.55 * side, stem + along])
		var tone := body.lightened(0.08) if side > 0.0 else body.darkened(0.24)
		# Darker at the stem gives each leaf a fold without a drawn midrib.
		colors.append_array([tone.darkened(0.3), tone, tone, tone, tone.lightened(0.12)])
		uvs.append_array([Vector2(0.0, timing), Vector2(0.22, timing), Vector2(0.5, timing), Vector2(0.8, timing), Vector2(1.0, timing)])
		indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3, first, first + 3, first + 4])


# Blossom: a cloud of soft pink blobs behind, with five-petalled flowers in front.
# Each spray's parts share one timing so a cluster sways as one.
static func _batch_blossom(
	points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, indices: PackedInt32Array,
	center: Vector2, size: float, seed_value: int
) -> void:
	var timing := fposmod(seed_value * 0.137, 1.0)
	var deep: Color = look["leaf_deep"]
	var mid: Color = look["leaf_mid"]
	var young: Color = look["leaf_young"]
	var blobs := 3 + absi(seed_value) % 2
	for blob in range(blobs):
		var at := center + Vector2(RootArt.noise(seed_value, 30 + blob) * size * 0.5, RootArt.noise(seed_value, 40 + blob) * size * 0.4)
		var uv_x := lerpf(0.3, 0.8, RootArt.noise(seed_value, 50 + blob) * 0.5 + 0.5)
		var radius := size * 0.55 * (1.0 + 0.1 * RootArt.noise(seed_value, 60 + blob))
		_batch_fan(points, colors, uvs, indices, at, radius, 8, deep, uv_x, timing)
		# A lighter, smaller blob sits high on each one so the cloud has a lit top.
		_batch_fan(points, colors, uvs, indices, at + Vector2(0.0, -radius * 0.2), radius * 0.6, 8, mid, uv_x, timing)
	var flowers := 4 + absi(seed_value) % 2
	for flower in range(flowers):
		var at := center + Vector2(RootArt.noise(seed_value, 70 + flower) * size * 0.7, RootArt.noise(seed_value, 80 + flower) * size * 0.6)
		var radius := size * 0.30 * (1.0 + 0.1 * RootArt.noise(seed_value, 90 + flower))
		var uv_x := lerpf(0.3, 0.8, RootArt.noise(seed_value, 100 + flower) * 0.5 + 0.5)
		var petal_color := mid.lerp(young, RootArt.noise(seed_value, 110 + flower) * 0.5 + 0.5)
		var turn := RootArt.noise(seed_value, 120 + flower) * PI
		for petal in range(5):
			var direction := Vector2.RIGHT.rotated(turn + TAU * petal / 5.0)
			_batch_petal(points, colors, uvs, indices, at, direction, radius, petal_color, uv_x, timing)
		_batch_fan(points, colors, uvs, indices, at, radius * 0.3, 6, FLOWER_CENTRE, uv_x, timing)


# Weeping strands: each spray hangs 2 or 3 thin twigs straight down, with narrow leaves in pairs.
# The strands stop above STRAND_FLOOR. UV.x grows along a strand so its end swings most.
static func _batch_strands(
	points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, indices: PackedInt32Array,
	root: Vector2, size: float, seed_value: int
) -> void:
	var deep: Color = look["leaf_deep"]
	var young: Color = look["leaf_young"]
	var strands := 2 + absi(seed_value) % 2
	for strand in range(strands):
		var length := lerpf(45.0, 95.0, RootArt.noise(seed_value, 130 + strand) * 0.5 + 0.5) * size / 15.0
		length = minf(length, STRAND_FLOOR - root.y)
		if length < 18.0:
			continue
		var sideways := RootArt.noise(seed_value, 140 + strand) * size * 0.6
		var timing := fposmod(seed_value * 0.137 + strand * 0.31, 1.0)
		# About one node per 6 px. The strand drifts sideways over its first quarter, then falls straight down.
		var nodes := maxi(4, roundi(length / 6.0))
		var path := PackedVector2Array()
		for node in range(nodes + 1):
			var t := float(node) / nodes
			path.append(Vector2(root.x + sideways * minf(1.0, t * 4.0), root.y + length * t))
		var last := path.size() - 1
		var first := points.size()
		for index in range(path.size()):
			var along := float(index) / last
			var perp := (path[mini(index + 1, last)] - path[maxi(index - 1, 0)]).orthogonal().normalized()
			var tone := deep.lerp(young, along)
			var uv := Vector2(3.5 * along, timing)
			points.append_array([path[index] + perp * 0.5, path[index] - perp * 0.5])
			colors.append_array([tone, tone])
			uvs.append_array([uv, uv])
		for index in range(last):
			var corner := first + index * 2
			indices.append_array([corner, corner + 1, corner + 2, corner + 1, corner + 3, corner + 2])
		# A pair of narrow leaves at each node, angled down and out.
		for node in range(1, path.size()):
			var along_t := float(node) / last
			for side in [-1.0, 1.0]:
				var leaf_length := lerpf(7.0, 10.0, RootArt.noise(seed_value, 150 + strand * 40 + node * 2 + int(side)) * 0.5 + 0.5)
				var direction := Vector2.RIGHT.rotated(PI / 2.0 + side * 0.7 + RootArt.noise(seed_value, 160 + strand * 40 + node) * 0.2)
				var stem := path[node]
				var tip := stem + direction * leaf_length
				if tip.y > STRAND_FLOOR:
					continue
				var across := direction.orthogonal() * leaf_length * 0.16
				var tone := deep.lerp(young, along_t)
				var uv := Vector2(3.5 * along_t + 0.3, timing)
				var leaf_first := points.size()
				points.append_array([stem, stem + direction * leaf_length * 0.5 + across, tip, stem + direction * leaf_length * 0.5 - across])
				colors.append_array([tone, tone, tone, tone])
				uvs.append_array([uv, uv, uv, uv])
				indices.append_array([leaf_first, leaf_first + 1, leaf_first + 2, leaf_first, leaf_first + 2, leaf_first + 3])


# One blossom petal: a small kite from the flower centre out to length.
static func _batch_petal(
	points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, indices: PackedInt32Array,
	centre: Vector2, direction: Vector2, length: float, color: Color, uv_x: float, timing: float
) -> void:
	var across := direction.orthogonal() * length * 0.35
	var uv := Vector2(uv_x, timing)
	var first := points.size()
	points.append_array([centre, centre + direction * length * 0.5 + across, centre + direction * length, centre + direction * length * 0.5 - across])
	colors.append_array([color, color, color, color])
	uvs.append_array([uv, uv, uv, uv])
	indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])


# A filled round shape as a fan of triangles around its centre.
# Needles: a dense bottle-brush tuft of thin triangles fanned around the centre. Darker ones go first,
# a few light ones point up on top. About one spray in five also has a small two-tone cone.
# Each spray's parts share one timing so the tuft sways as one.
static func _batch_needles(
	points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, indices: PackedInt32Array,
	center: Vector2, size: float, seed_value: int
) -> void:
	var timing := fposmod(seed_value * 0.137, 1.0)
	var deep: Color = look["leaf_deep"]
	var mid: Color = look["leaf_mid"]
	var young: Color = look["leaf_young"]
	for needle in range(26):
		var angle: float
		var tone: Color
		if needle < 14:
			angle = TAU * (float(needle) + 0.4 * RootArt.noise(seed_value, 140 + needle)) / 26.0
			tone = deep
		elif needle < 22:
			angle = TAU * (float(needle) + 0.4 * RootArt.noise(seed_value, 140 + needle)) / 26.0
			tone = mid
		else:
			angle = -PI * 0.5 + (float(needle) - 23.5) * 0.35 + 0.1 * RootArt.noise(seed_value, 140 + needle)
			tone = young
		var dir := Vector2.RIGHT.rotated(angle)
		# Longer to the sides and up, shorter where they point down.
		var length := size * 1.3 * (1.0 - 0.3 * maxf(0.0, dir.y)) * (0.9 + 0.1 * absf(dir.x))
		length *= 0.95 + 0.05 * RootArt.noise(seed_value, 170 + needle)
		var across := dir.orthogonal() * 1.3
		var first := points.size()
		points.append_array([center + across, center - across, center + dir * length])
		colors.append_array([tone.darkened(0.25), tone.darkened(0.25), tone.lightened(0.1)])
		uvs.append_array([Vector2(0.0, timing), Vector2(0.0, timing), Vector2(0.7, timing)])
		indices.append_array([first, first + 1, first + 2])
	if absi(seed_value) % 5 == 0:
		_batch_cone(points, colors, uvs, indices, center, timing)


# A small cone for a needle spray: about 5 x 8 px, lighter in the middle and darker at the rim.
static func _batch_cone(
	points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, indices: PackedInt32Array,
	at: Vector2, timing: float
) -> void:
	var light := Color("#9a7246")
	var dark := Color("#5e4026")
	var first := points.size()
	points.append(at)
	colors.append(light)
	uvs.append(Vector2(0.0, timing))
	for side in range(8):
		var angle := TAU * side / 8.0
		points.append(at + Vector2(cos(angle) * 2.5, sin(angle) * 4.0))
		colors.append(dark)
		uvs.append(Vector2(0.0, timing))
	for side in range(8):
		indices.append_array([first, first + 1 + side, first + 1 + (side + 1) % 8])


# Palm fronds: 5 or 6 long fronds fanned out from the spray's centre, arching out and drooping at the tips.
# Back fronds are darker and go first. Each is a thin midrib with 7 or 8 pairs of broad leaflets,
# longest in the middle. Every third spray also gets 2 or 3 coconuts at its centre.
static func _batch_fronds(
	points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, indices: PackedInt32Array,
	center: Vector2, size: float, seed_value: int, angle: float
) -> void:
	var timing := fposmod(seed_value * 0.137, 1.0)
	var deep: Color = look["leaf_deep"]
	var mid: Color = look["leaf_mid"]
	var young: Color = look["leaf_young"]
	var fronds := 5 + absi(seed_value) % 2
	var back_count := int(fronds * 0.5)
	var up := lerp_angle(angle, -PI * 0.5, 0.6)
	for frond in range(fronds):
		var body := deep if frond < back_count else mid
		var heading := up + lerpf(-1.6, 1.6, float(frond) / (fronds - 1)) + 0.12 * RootArt.noise(seed_value, 500 + frond)
		var length := size * 2.7 * (0.92 + 0.08 * RootArt.noise(seed_value, 510 + frond))
		# A quadratic curve: out along the heading, then the tip droops down.
		var control := center + Vector2.RIGHT.rotated(heading) * length * 0.75
		var tip := center + Vector2.RIGHT.rotated(heading) * length * 0.8 + Vector2(0.0, length * 0.34)
		var segments := 5
		var path := PackedVector2Array()
		for node in range(segments + 1):
			var t := float(node) / segments
			path.append(center.lerp(control, t).lerp(control.lerp(tip, t), t))
		# The midrib is a thin strip in leaf_young.
		var first := points.size()
		for node in range(segments + 1):
			var perp := (path[mini(node + 1, segments)] - path[maxi(node - 1, 0)]).orthogonal().normalized()
			points.append_array([path[node] + perp * 0.9, path[node] - perp * 0.9])
			colors.append_array([young, young])
			var uv := Vector2(1.6 * float(node) / segments, timing)
			uvs.append_array([uv, uv])
		for node in range(segments):
			var corner := first + node * 2
			indices.append_array([corner, corner + 1, corner + 2, corner + 1, corner + 3, corner + 2])
		# Narrow pointed leaflets in pairs, angled towards the tip and pulled down a little by gravity.
		var pairs := 7 + absi(seed_value + frond) % 2
		for pair in range(pairs):
			var t := lerpf(0.12, 0.95, float(pair) / (pairs - 1))
			var at := center.lerp(control, t).lerp(control.lerp(tip, t), t)
			var along := ((control - center) * (1.0 - t) + (tip - control) * t).normalized()
			for side_index in range(2):
				var side := -1.0 if side_index == 0 else 1.0
				var leaflet_length := size * 0.78 * (0.35 + 0.65 * sin(PI * t)) * (0.9 + 0.1 * RootArt.noise(seed_value, 520 + frond * 32 + pair * 2 + side_index))
				var direction := (along * 0.6 + along.orthogonal() * side * 0.8 + Vector2(0.0, 0.25)).normalized()
				var across := direction.orthogonal() * leaflet_length * 0.17
				var tone := body.darkened(0.1) if side < 0.0 else body
				var leaflet := points.size()
				points.append_array([at + across, at - across, at + direction * leaflet_length])
				colors.append_array([tone, tone, tone.lerp(young, 0.6)])
				uvs.append_array([Vector2(1.6 * t, timing), Vector2(1.6 * t, timing), Vector2(1.6 * minf(1.0, t + 0.08), timing)])
				indices.append_array([leaflet, leaflet + 1, leaflet + 2])
	if absi(seed_value) % 3 == 0:
		var nuts := 2 + int(RootArt.noise(seed_value, 600) > 0.0)
		for nut in range(nuts):
			var at := center + Vector2(lerpf(-4.5, 4.5, float(nut) / (nuts - 1)) + RootArt.noise(seed_value, 610 + nut), 3.0 + absf(RootArt.noise(seed_value, 620 + nut)) * 1.5)
			_batch_fan(points, colors, uvs, indices, at, 4.0, 8, OUTLINE, 0.0, timing)
			_batch_fan(points, colors, uvs, indices, at, 3.2, 8, Color("#6b4427"), 0.0, timing)
			_batch_fan(points, colors, uvs, indices, at + Vector2(-1.0, -1.0), 1.1, 6, Color("#a77a4c"), 0.0, timing)


# Ginkgo: 7 to 9 fan-shaped leaves on short stalks, pointing in all directions and denser upwards.
# Back leaves go first in leaf_mid; front leaves are lighter, with leaf_young at the rim.
static func _batch_fans(
	points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, indices: PackedInt32Array,
	center: Vector2, size: float, seed_value: int, angle: float
) -> void:
	var timing := fposmod(seed_value * 0.137, 1.0)
	var deep: Color = look["leaf_deep"]
	var mid: Color = look["leaf_mid"]
	var young: Color = look["leaf_young"]
	var twig: Color = look["twig"]
	var leaves := 7 + absi(seed_value) % 3
	var turn := lerp_angle(angle, -PI * 0.5, 0.5)
	for layer in range(2):
		var rim_color := mid if layer == 0 else young
		for item in range(layer, leaves, 2):
			# Spread runs from -1 to 1; the power packs leaves closer together near the middle, which points up.
			var spread := float(item) / (leaves - 1) * 2.0 - 1.0
			var heading := turn + signf(spread) * pow(absf(spread), 1.5) * PI * 0.9 + 0.15 * RootArt.noise(seed_value, 700 + item)
			var direction := Vector2.RIGHT.rotated(heading)
			var stalk_end := center + direction * size * 0.35
			var stalk := direction.orthogonal() * 0.6
			var first := points.size()
			points.append_array([center + stalk, center - stalk, stalk_end])
			colors.append_array([twig, twig, twig])
			uvs.append_array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
			indices.append_array([first, first + 1, first + 2])
			# The fan: a narrow base at the stalk end, six wedges out to a wavy rim that opens to about 110 degrees.
			var length := size * 0.75 * (0.9 + 0.1 * RootArt.noise(seed_value, 720 + item))
			var fan := points.size()
			points.append(stalk_end)
			colors.append(deep)
			uvs.append(Vector2(0.0, timing))
			for rim in range(7):
				var radius := length * (1.0 + 0.05 * RootArt.noise(seed_value, 730 + item * 8 + rim))
				if rim == 3:
					# The notch: the middle rim point is pulled in by 25%.
					radius *= 0.75
				points.append(stalk_end + Vector2.RIGHT.rotated(heading + lerpf(-0.96, 0.96, float(rim) / 6.0)) * radius)
				colors.append(rim_color)
				uvs.append(Vector2(0.9, timing))
			for wedge in range(6):
				indices.append_array([fan, fan + 1 + wedge, fan + 2 + wedge])


# Short dark spikes on alternating sides of a branch, about every 22 px along its path.
# Their sides and lengths come from RootArt.noise, so they stay still between frames.
static func _thorns(canvas: CanvasItem, path: PackedVector2Array, widths: PackedFloat32Array, seed_value: int) -> void:
	var dark: Color = look["bark_shade"]
	var pale := Color("#e9e4d6")
	var travelled := 0.0
	var next_at := 11.0
	var spike := 0
	for index in range(1, path.size()):
		travelled += path[index].distance_to(path[index - 1])
		if travelled < next_at:
			continue
		next_at += 22.0
		var tangent := (path[mini(index + 1, path.size() - 1)] - path[maxi(index - 1, 0)]).normalized()
		var outward := tangent.orthogonal() * (1.0 if spike % 2 == 0 else -1.0)
		var spike_length := 5.0 + 2.0 * absf(RootArt.noise(seed_value, 200 + spike))
		var base := path[index] + outward * widths[index] * 0.5
		var direction := (outward + tangent * 0.5).normalized()
		var tip := base + direction * spike_length
		canvas.draw_colored_polygon(PackedVector2Array([base - tangent * 1.2, base + tangent * 1.2, tip]), dark)
		var pale_at := tip - direction * 1.8
		canvas.draw_colored_polygon(PackedVector2Array([pale_at - tangent * 0.5, pale_at + tangent * 0.5, tip]), pale)
		spike += 1


static func _batch_fan(
	points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, indices: PackedInt32Array,
	centre: Vector2, radius: float, sides: int, color: Color, uv_x: float, timing: float
) -> void:
	var uv := Vector2(uv_x, timing)
	var first := points.size()
	points.append(centre)
	colors.append(color)
	uvs.append(uv)
	for side in range(sides):
		var angle := TAU * side / sides
		points.append(centre + Vector2(cos(angle), sin(angle)) * radius)
		colors.append(color)
		uvs.append(uv)
	for side in range(sides):
		indices.append_array([first, first + 1 + side, first + 1 + (side + 1) % sides])


# The clickable marker for a repeatable upgrade: a larger leaf-shaped bud with level pips beneath.
static func repeat_bud(
	canvas: CanvasItem, center: Vector2, level: int, max_level: int, affordable: bool, hovered: bool, time: float,
	in_bloom := false
) -> void:
	var pips := maxi(1, max_level)
	var filled := clampi(level, 0, pips)
	var golden := max_level > 0 and filled >= max_level
	var stem := center + Vector2(0.0, 11.0)
	var up := -PI / 2.0
	var length := 22.0
	# A dark patch keeps the bud and its pips readable among the leaves.
	canvas.draw_circle(center + Vector2(0.0, 2.0), 19.0, Color(OUTLINE, 0.32))
	canvas.draw_circle(center + Vector2(0.0, 2.0), 15.0, Color(OUTLINE, 0.4))
	if affordable:
		var pulse := 0.5 + 0.5 * sin(time * 2.0)
		canvas.draw_circle(center, 17.0 + pulse, Color(0.6, 1.0, 0.5, 0.12 + 0.06 * pulse))
	if hovered:
		canvas.draw_polyline(_ring(center, 15.0, 18.0, 71, 0.05), CREAM, 2.0, true)
	if in_bloom:
		_flower(canvas, center, time)
	else:
		canvas.draw_colored_polygon(_almond(stem, up, length, 1.6, 0), OUTLINE)
		var body := Color("#e0b84a") if golden else Color("#7fae4a")
		canvas.draw_colored_polygon(_almond(stem, up, length, 0.0, 1), body.lightened(0.1))
		canvas.draw_colored_polygon(_almond(stem, up, length, 0.0, -1), body.darkened(0.25))
		canvas.draw_line(stem, stem + Vector2.UP * length * 0.92, body.lightened(0.3), 1.0, true)
	for index in range(pips):
		var along := 0.5 if pips == 1 else float(index) / (pips - 1)
		var pip := center + Vector2(lerpf(-9.0, 9.0, along), 16.0 + sin(along * PI) * 2.5)
		canvas.draw_circle(pip, 2.3, OUTLINE)
		canvas.draw_circle(pip, 1.6, Color("#9fd65c") if index < filled else Color("#1d2b1f"))


# An open flower that turns a little in the wind.
static func _flower(canvas: CanvasItem, center: Vector2, time: float) -> void:
	var turn := 0.12 * sin(time * 0.9 + center.x)
	for petal in range(6):
		canvas.draw_colored_polygon(_almond(center, turn + petal * TAU / 6.0, 14.0, 1.8, 0), OUTLINE)
	for petal in range(6):
		var angle := turn + petal * TAU / 6.0
		canvas.draw_colored_polygon(_almond(center, angle, 13.0, 0.4, 0), Color("#f7c8dc") if petal % 2 == 0 else Color("#fde0ea"))
	canvas.draw_circle(center, 4.6, OUTLINE)
	canvas.draw_circle(center, 3.6, Color("#e8c04a"))


# Dark bark tone for knots and holes; the lit and shade tones come from look.
const BARK_DARK_TONE := Color("#2c1b10")


static func _almond(stem: Vector2, angle: float, length: float, widen: float, side: int) -> PackedVector2Array:
	var along := Vector2.RIGHT.rotated(angle)
	var across := along.orthogonal()
	var half := length * 0.27 + widen
	var points := PackedVector2Array([stem])
	if side >= 0:
		for along_t in [0.2, 0.5, 0.8]:
			points.append(stem + along * length * along_t + across * half * sin(PI * along_t))
	points.append(stem + along * length)
	if side < 0:
		points.clear()
		points.append(stem)
		for along_t in [0.2, 0.5, 0.8]:
			points.append(stem + along * length * along_t - across * half * sin(PI * along_t))
		points.append(stem + along * length)
	elif side == 0:
		for along_t in [0.8, 0.5, 0.2]:
			points.append(stem + along * length * along_t - across * half * sin(PI * along_t))
	return points


# Wavy lengthwise grooves. max_grooves lets cherry bark keep only one.
static func _grooves(canvas: CanvasItem, path: PackedVector2Array, widths: PackedFloat32Array, seed_value: int, max_grooves: int = 9) -> void:
	var count := mini(2 + absi(seed_value) % 3, max_grooves)
	var last := path.size() - 1
	for groove in range(count):
		var frac := (float(groove) + 0.5) / count * 2.0 - 1.0
		var line := PackedVector2Array()
		for index in range(path.size()):
			var side := (path[mini(index + 1, last)] - path[maxi(index - 1, 0)]).orthogonal().normalized()
			line.append(path[index] + side * widths[index] * 0.3 * (frac + RootArt.noise(seed_value, 40 + groove * 9 + index) * 0.08))
		canvas.draw_polyline(line, Color(OUTLINE, 0.5), 1.0, true)


# Cherry bark: short pale dashes across the limb, each with a thin dark line under it.
# Birch bark (band_color in look): longer dark marks of varying thickness, some starting at one edge.
# A dash runs across the local direction of the limb, not the screen's horizontal.
static func _lenticels(canvas: CanvasItem, path: PackedVector2Array, widths: PackedFloat32Array, seed_value: int, tone: Color) -> void:
	var banded := look.has("band_color")
	var pale := tone if banded else tone.lightened(0.2)
	var last := path.size() - 1
	var walked := 0.0
	var next_at := 4.0
	var mark := 0
	for index in range(1, path.size()):
		walked += path[index].distance_to(path[index - 1])
		if walked < next_at:
			continue
		var tangent := (path[mini(index + 1, last)] - path[maxi(index - 1, 0)]).normalized()
		var across := tangent.orthogonal()
		# Seeded places along the limb, and seeded lengths of 30% to 60% of its width.
		var mid := path[index] + tangent * RootArt.noise(seed_value, 200 + mark) * 2.0
		var length := widths[index] * lerpf(0.3, 0.6, RootArt.noise(seed_value, 300 + mark) * 0.5 + 0.5)
		var thickness := 2.0
		if banded:
			length = widths[index] * lerpf(0.45, 0.95, RootArt.noise(seed_value, 300 + mark) * 0.5 + 0.5)
			thickness = lerpf(1.5, 3.0, RootArt.noise(seed_value, 500 + mark) * 0.5 + 0.5)
			# Every third mark sits against one edge, so its end touches the edge of the bark.
			if mark % 3 == 2:
				mid += across * signf(RootArt.noise(seed_value, 600 + mark)) * (widths[index] * 0.5 - length * 0.5)
		var from := mid - across * length * 0.5
		var to := mid + across * length * 0.5
		# Birch marks are dark and have no pale shadow line under them.
		if not banded:
			canvas.draw_line(from + Vector2(0.0, 1.2), to + Vector2(0.0, 1.2), Color(OUTLINE, 0.5), 1.0, true)
		canvas.draw_line(from, to, pale, thickness, true)
		mark += 1
		next_at = walked + 9.0 + RootArt.noise(seed_value, 400 + mark) * 1.5


# Palm rings: curved cross scars about every 7 px along a trunk or thick branch, over its full width.
# Each is a dark arc in bark_shade with a thin bark_lit line just above it.
static func _rings(canvas: CanvasItem, path: PackedVector2Array, widths: PackedFloat32Array, seed_value: int) -> void:
	var shade: Color = look["bark_shade"]
	var lit: Color = look["bark_lit"]
	var last := path.size() - 1
	var walked := 0.0
	var next_at := 3.0
	var ring := 0
	for index in range(1, path.size()):
		walked += path[index].distance_to(path[index - 1])
		if walked < next_at:
			continue
		var tangent := (path[mini(index + 1, last)] - path[maxi(index - 1, 0)]).normalized()
		var across := tangent.orthogonal()
		var arc := PackedVector2Array()
		var top := PackedVector2Array()
		for step in range(7):
			var t := float(step) / 6.0
			# The arc bows towards the base in the middle, and runs from edge to edge.
			var at := path[index] + across * lerpf(-0.5, 0.5, t) * widths[index] - tangent * sin(PI * t) * 1.6
			arc.append(at)
			top.append(at + tangent * 1.8)
		canvas.draw_polyline(arc, shade, 1.2, true)
		canvas.draw_polyline(top, lit, 1.0, true)
		ring += 1
		next_at = walked + 7.0 + RootArt.noise(seed_value, 420 + ring) * 0.8


# Irregular filled blob: points around an ellipse, each pushed in or out by seeded noise.
static func _ellipse(center: Vector2, rx: float, ry: float, seed_value: int, rough: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(10):
		var angle := TAU * index / 10.0
		var push := 1.0 + RootArt.noise(seed_value, index) * rough
		points.append(center + Vector2(cos(angle) * rx, sin(angle) * ry) * push)
	return points


# Same as _ellipse but closed as a line loop, for rings.
static func _ring(center: Vector2, rx: float, ry: float, seed_value: int, rough: float) -> PackedVector2Array:
	var points := _ellipse(center, rx, ry, seed_value, rough)
	points.append(points[0])
	return points


# The part of a path up to fraction t of its length, ending on an interpolated point.
static func _cut(path: PackedVector2Array, t: float) -> PackedVector2Array:
	var total := 0.0
	for index in range(path.size() - 1):
		total += path[index].distance_to(path[index + 1])
	var want := total * clampf(t, 0.0, 1.0)
	var out := PackedVector2Array([path[0]])
	var walked := 0.0
	for index in range(path.size() - 1):
		var from := path[index]
		var to := path[index + 1]
		var segment := from.distance_to(to)
		if walked + segment >= want:
			out.append(from.lerp(to, 0.0 if segment == 0.0 else (want - walked) / segment))
			return out
		walked += segment
		out.append(to)
	return out
