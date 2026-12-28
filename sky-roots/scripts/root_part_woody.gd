extends RefCounted

# Each part reads by its silhouette: feeder by its hairy fringe, bend by its knuckle,
# fork by its glowing crotch, bulb by its swollen body, lightning by its jagged
# charred zigzag, taproot by its ring creases, creeper by its braided vine,
# weeper by its hanging strands. Shared wood drawing comes from root_art.gd.

const RootArt := preload("res://scripts/root_art.gd")


# Draws one root piece in local space: it starts at (0, 0) and grows toward +X.
static func draw(
	canvas: CanvasItem, part_id: String, to_canvas: Transform2D,
	color: Color, seed_value: int, time: float
) -> void:
	canvas.draw_set_transform_matrix(to_canvas)
	match part_id:
		"feeder":
			_draw_feeder(canvas, color, seed_value, time)
		"bend":
			_draw_bend(canvas, color, seed_value)
		"fork":
			_draw_fork(canvas, color, seed_value)
		"bulb":
			_draw_bulb(canvas, color, seed_value)
		"lightning":
			_draw_lightning(canvas, color, seed_value, time)
		"taproot":
			_draw_taproot(canvas, color, seed_value, time)
		"creeper":
			_draw_creeper(canvas, color, seed_value, time)
		"weeper":
			_draw_weeper(canvas, color, seed_value, time)
		_:
			push_warning("Unknown root part: " + part_id)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


# Fibrous drinking root: a brush of fine hairs, four side stubs, water beads on the tips.
static func _draw_feeder(canvas: CanvasItem, color: Color, seed_value: int, time: float) -> void:
	var wood := color.lerp(RootArt.BARK, 0.06).lightened(0.08)
	wood.a = color.a
	var hair := Color(wood.lightened(0.3), color.a * 0.85)
	var ink := Color(RootArt.BARK_DARK, color.a)

	# Hairs go first so the strand covers their roots.
	for index in range(18):
		var along := 6.0 + index * 5.6
		var middle := clampf(1.0 - absf(along - 54.0) / 54.0, 0.0, 1.0)
		var length := lerpf(4.0, 13.0, middle)
		var half := lerpf(8.0, 4.0, along / 108.0) * 0.8
		for side_index in range(2):
			var side := -1.0 if side_index == 0 else 1.0
			var key := seed_value + index * 2 + side_index
			var heading := Vector2(0.55, side * 0.85).normalized().rotated(
				RootArt.noise(key, 1) * 0.2 + sin(time * 0.7 + index) * 0.06)
			var base := Vector2(along, side * half)
			var mid := base + heading * length * 0.55 + heading.orthogonal() * RootArt.noise(key, 2) * 1.2
			var tip := base + heading * length
			canvas.draw_polyline(PackedVector2Array([base, mid, tip]), hair, 1.0, true)
			canvas.draw_line(mid, mid + heading.rotated(side * 0.6) * length * 0.4, hair, 0.8, true)
			if side > 0.0 and index % 6 == 3:
				canvas.draw_circle(tip, 1.5, Color(0.72, 0.92, 0.98, color.a * (0.6 + 0.4 * sin(time * 1.6 + index))))
				canvas.draw_circle(tip + Vector2(-0.4, -0.4), 0.5, Color(1.0, 1.0, 1.0, color.a * 0.9))

	# Side stubs, mirrored above and below.
	var stubs: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(43, -5), Vector2(35, -17)]),
		PackedVector2Array([Vector2(67, -4), Vector2(61, -16)]),
		PackedVector2Array([Vector2(43, 5), Vector2(35, 17)]),
		PackedVector2Array([Vector2(67, 4), Vector2(61, 16)]),
	]
	for stub_index in range(stubs.size()):
		RootArt.limb(canvas, stubs[stub_index], 3.6, 2.0, wood, 1.0)

	var spine := PackedVector2Array()
	for index in range(13):
		spine.append(Vector2(108.0 * index / 12.0, 0.0))
	spine = RootArt.wobble(spine, seed_value, 1.2)
	RootArt.limb(canvas, spine, 16.0, 8.0, wood, 1.5)

	# Knobbly collar over the previous piece's port.
	canvas.draw_circle(Vector2.ZERO, 7.0, ink)
	canvas.draw_circle(Vector2.ZERO, 6.0, wood)
	canvas.draw_circle(Vector2(2.4, -3.0), 2.6, wood.lightened(0.12))
	canvas.draw_circle(Vector2(-2.6, 2.0), 2.2, wood.darkened(0.15))


# Wrung elbow: a twisted knuckle at the bend with spiral grooves along the bark.
static func _draw_bend(canvas: CanvasItem, color: Color, seed_value: int) -> void:
	var wood := color.lerp(RootArt.BARK, 0.06).lightened(0.08)
	wood.a = color.a
	var ink := Color(RootArt.BARK_DARK, color.a)
	var spine := PackedVector2Array([
		Vector2(0, -3), Vector2(20, -3), Vector2(39, -3), Vector2(53, -9),
		Vector2(61, -18), Vector2(69, -29), Vector2(83, -46), Vector2(101, -56), Vector2(114, -61),
	])
	RootArt.limb(canvas, spine, 9.0, 8.0, wood, 1.5)

	# Spiral grooves: each one slants across the bark, so the bark reads as wrung.
	for index in range(1, spine.size()):
		var near := spine[index - 1]
		var far := spine[index]
		var along := (far - near).normalized()
		var across := along.orthogonal()
		for step in range(2):
			var at := near.lerp(far, 0.3 + 0.4 * step)
			canvas.draw_line(at + across * 4.0 - along * 2.5, at - across * 4.0 + along * 2.5,
				Color(ink, ink.a * 0.7), 1.2, true)

	# The knuckle is a gnarled lump, lit from the upper left.
	var knuckle_centre := Vector2(57, -12)
	var knuckle := PackedVector2Array()
	var knuckle_ink := PackedVector2Array()
	for index in range(12):
		var angle := TAU * index / 12.0
		var ring := Vector2(cos(angle) * 12.5, sin(angle) * 9.5).rotated(-0.85)
		knuckle.append(knuckle_centre + ring * (1.0 + RootArt.noise(seed_value, index) * 0.06))
		knuckle_ink.append(knuckle_centre + ring * 1.22)
	canvas.draw_colored_polygon(RootArt.gnarl(knuckle_ink, seed_value, 0.6), ink)
	canvas.draw_colored_polygon(RootArt.gnarl(knuckle, seed_value + 1, 0.6), wood.lightened(0.08))
	var lit := PackedVector2Array()
	for index in range(8):
		var angle := TAU * index / 8.0
		lit.append(knuckle_centre + Vector2(-1.8, -1.8) + Vector2(cos(angle) * 6.5, sin(angle) * 4.2).rotated(-0.85))
	canvas.draw_colored_polygon(lit, wood.lightened(0.25))

	canvas.draw_circle(Vector2.ZERO, 7.0, ink)
	canvas.draw_circle(Vector2.ZERO, 6.0, wood)
	canvas.draw_circle(Vector2(2.4, -3.0), 2.6, wood.lightened(0.12))
	canvas.draw_circle(Vector2(-2.6, 2.0), 2.2, wood.darkened(0.15))


# Y-shaped wishbone with a swollen crotch that glows amber where it splits.
static func _draw_fork(canvas: CanvasItem, color: Color, seed_value: int) -> void:
	var wood := color.lerp(RootArt.BARK, 0.06).lightened(0.08)
	wood.a = color.a
	var ink := Color(RootArt.BARK_DARK, color.a)
	var amber := Color("#f2b84b")
	var crotch := Vector2(46, 0)

	var stem := PackedVector2Array([Vector2(0, 0), Vector2(15, 0), Vector2(30, 0), Vector2(45, 0)])
	var upper := PackedVector2Array()
	var first := RootArt.curve(Vector2(45, 0), Vector2(70, -10), Vector2(84, -37), 8)
	var second := RootArt.curve(Vector2(84, -37), Vector2(98, -46), Vector2(114, -48), 6)
	upper.append_array(first)
	for index in range(1, second.size()):
		upper.append(second[index])
	upper = RootArt.wobble(upper, seed_value, 0.8)
	var lower := PackedVector2Array()
	for index in range(upper.size()):
		lower.append(Vector2(upper[index].x, -upper[index].y))

	# The crotch's dark rim goes under the arms; its wood face goes over their roots.
	canvas.draw_circle(crotch, 9.2, ink)
	RootArt.limb(canvas, stem, 9.0, 12.0, wood, 1.5)
	RootArt.limb(canvas, upper, 12.0, 8.5, wood, 1.5)
	RootArt.limb(canvas, lower, 12.0, 8.5, wood, 1.5)
	canvas.draw_circle(crotch, 7.6, wood.lightened(0.05))
	canvas.draw_circle(crotch + Vector2(-1.0, -1.5), 4.5, wood.lightened(0.2))

	# Warm amber glow in the split.
	canvas.draw_circle(crotch + Vector2(2.0, 0.0), 10.0, Color(amber, color.a * 0.14))
	canvas.draw_circle(crotch + Vector2(2.0, 0.0), 6.5, Color(amber, color.a * 0.24))
	canvas.draw_circle(crotch + Vector2(2.0, 0.0), 3.5, Color(amber.lightened(0.3), color.a * 0.45))

	canvas.draw_circle(Vector2.ZERO, 7.0, ink)
	canvas.draw_circle(Vector2.ZERO, 6.0, wood)
	canvas.draw_circle(Vector2(2.4, -3.0), 2.6, wood.lightened(0.12))
	canvas.draw_circle(Vector2(-2.6, 2.0), 2.2, wood.darkened(0.15))


# Onion bulb: thin neck, swollen papery body with vertical skin bands, peeling flaps and a green shoot.
static func _draw_bulb(canvas: CanvasItem, color: Color, seed_value: int) -> void:
	var wood := color.lerp(RootArt.BARK, 0.06).lightened(0.08)
	wood.a = color.a
	var ink := Color(RootArt.BARK_DARK, color.a)
	var paper := Color("#e9cf9b")

	var count := 34
	var top := PackedVector2Array()
	var low := PackedVector2Array()
	for index in range(count + 1):
		var along := 134.0 * index / count
		var half := 5.0
		if along >= 60.0 and along < 100.0:
			var t := (along - 60.0) / 40.0
			half = lerpf(5.0, 13.0, t * t * (3.0 - 2.0 * t))
		elif along >= 100.0:
			half = lerpf(13.0, 4.0, pow((along - 100.0) / 34.0, 1.3))
		if index > 0 and index < count:
			half += RootArt.noise(seed_value, index) * 0.5
		top.append(Vector2(along, -half))
		low.append(Vector2(along, half))

	var outer_top := PackedVector2Array()
	var outer_low := PackedVector2Array()
	for index in range(top.size()):
		outer_top.append(top[index] - Vector2(0, 1.5))
		outer_low.append(low[index] + Vector2(0, 1.5))
	RootArt.strip(canvas, outer_top, outer_low, ink, ink)
	RootArt.strip(canvas, top, low, wood.lightened(0.12), wood.darkened(0.25))

	# Light across the upper third.
	var shine := wood.lightened(0.3)
	var mid := PackedVector2Array()
	for index in range(top.size()):
		mid.append(Vector2(top[index].x, top[index].y * 0.4))
	RootArt.strip(canvas, top, mid, Color(shine, color.a * 0.55), Color(shine, 0.0))

	# Papery skin bands running across the bulb.
	for band in range(5):
		var band_x := 64.0 + band * 9.0
		var band_index := int(band_x / 134.0 * count)
		var band_half := -top[band_index].y
		var arc := PackedVector2Array()
		for step in range(9):
			var fraction := step / 8.0
			arc.append(Vector2(band_x + sin(PI * fraction) * 2.2, lerpf(-0.8, 0.8, fraction) * band_half))
		canvas.draw_polyline(arc, Color(ink, color.a * 0.45), 1.0, true)

	# Round off the port end.
	canvas.draw_circle(Vector2(134, 0), 5.3, ink)
	canvas.draw_circle(Vector2(134, 0), 4.0, wood.darkened(0.1))

	# Peeling skins curl off the upper and lower shoulders.
	RootArt.ribbon(canvas, PackedVector2Array([Vector2(96, -12), Vector2(106, -19), Vector2(114, -22), Vector2(116, -18)]),
		PackedFloat32Array([3.0, 2.2, 1.4, 0.6]), Color(paper, color.a * 0.9), Color(paper.darkened(0.25), color.a * 0.9))
	RootArt.ribbon(canvas, PackedVector2Array([Vector2(90, 11), Vector2(100, 15), Vector2(108, 13)]),
		PackedFloat32Array([2.4, 1.6, 0.5]), Color(paper, color.a * 0.8), Color(paper.darkened(0.25), color.a * 0.8))

	# Green shoot tip at the port.
	canvas.draw_polyline(PackedVector2Array([Vector2(131, 0), Vector2(137, -2), Vector2(142, -6)]),
		Color(RootArt.SPROUT, color.a), 1.8, true)
	RootArt.leaf(canvas, Vector2(142, -6), -0.9, color.a)
	RootArt.leaf(canvas, Vector2(137, -2), 0.5, color.a)

	canvas.draw_circle(Vector2.ZERO, 7.0, ink)
	canvas.draw_circle(Vector2.ZERO, 6.0, wood)
	canvas.draw_circle(Vector2(2.4, -3.0), 2.6, wood.lightened(0.12))
	canvas.draw_circle(Vector2(-2.6, 2.0), 2.2, wood.darkened(0.15))


# Charred zigzag with glowing gold cracks and a spark that runs along it.
static func _draw_lightning(canvas: CanvasItem, color: Color, seed_value: int, time: float) -> void:
	var charred := color.lerp(RootArt.BARK_DARK, 0.68)
	charred.a = color.a
	var ink := Color(RootArt.BARK_DARK, color.a)
	var gold := Color(1.0, 0.92, 0.62, color.a)
	var spine := PackedVector2Array([
		Vector2(0, 0), Vector2(48, 0), Vector2(70, -14), Vector2(86, -33), Vector2(90, -28), Vector2(130, -27.5),
	])

	var outer := PackedFloat32Array()
	var body := PackedFloat32Array()
	for index in range(spine.size()):
		outer.append(11.5)
		body.append(8.0)
	RootArt.ribbon(canvas, spine, outer, ink, ink)
	RootArt.ribbon(canvas, spine, body, charred.lightened(0.08), charred.darkened(0.2))

	# Pale gold crack running down the spine, with jagged edges.
	var crack := PackedVector2Array()
	for index in range(1, spine.size()):
		var near := spine[index - 1]
		var far := spine[index]
		var across := (far - near).normalized().orthogonal()
		for step in range(3):
			crack.append(near.lerp(far, step / 3.0) + across * 1.4 * RootArt.noise(seed_value, index * 3 + step))
	crack.append(spine[spine.size() - 1])
	canvas.draw_polyline(crack, Color(gold, color.a * 0.35), 3.0, true)
	canvas.draw_polyline(crack, gold, 1.0, true)
	for index in range(2, 4):
		var corner := spine[index]
		canvas.draw_line(corner + Vector2(-2.5, -2.5), corner + Vector2(2.5, 2.5), Color(gold, color.a * 0.8), 1.0, true)

	# A spark crawls along the spine for part of each cycle.
	var cycle := fposmod(time * 0.3, 1.0)
	if cycle < 0.45:
		var travel := cycle / 0.45
		var total := 0.0
		for index in range(1, spine.size()):
			total += spine[index - 1].distance_to(spine[index])
		var target := travel * total
		var spark := spine[spine.size() - 1]
		for index in range(1, spine.size()):
			var segment := spine[index - 1].distance_to(spine[index])
			if target <= segment:
				spark = spine[index - 1].lerp(spine[index], target / segment)
				break
			target -= segment
		canvas.draw_circle(spark, 3.6, Color(gold, color.a * 0.25))
		canvas.draw_circle(spark, 1.4, Color(1.0, 1.0, 0.9, color.a * (1.0 - travel * 0.5)))

	canvas.draw_circle(spine[spine.size() - 1], 4.5, ink)
	canvas.draw_circle(spine[spine.size() - 1], 3.0, charred)

	canvas.draw_circle(Vector2.ZERO, 7.0, ink)
	canvas.draw_circle(Vector2.ZERO, 6.0, charred.lightened(0.1))
	canvas.draw_circle(Vector2(2.4, -3.0), 2.6, charred.lightened(0.2))
	canvas.draw_circle(Vector2(-2.6, 2.0), 2.2, charred)


# Carrot-like taproot: orange-red skin that deepens toward the tip, with ring creases and whiskers.
static func _draw_taproot(canvas: CanvasItem, color: Color, seed_value: int, time: float) -> void:
	var ink := Color(RootArt.BARK_DARK, color.a)
	var shallow := color.lightened(0.06)
	shallow.a = color.a
	var deep := color.darkened(0.3).lerp(RootArt.BARK_DARK, 0.2)
	deep.a = color.a

	var spine := PackedVector2Array()
	for index in range(19):
		spine.append(Vector2(170.0 * index / 18.0, 0.0))
	spine = RootArt.wobble(spine, seed_value, 1.0)
	var widths := PackedFloat32Array()
	for index in range(spine.size()):
		widths.append(lerpf(16.0, 8.0, spine[index].x / 170.0))
	var outer := PackedFloat32Array()
	for index in range(widths.size()):
		outer.append(widths[index] + 3.0)
	RootArt.ribbon(canvas, spine, outer, ink, ink)

	# Colour steps from shallow at the crown to deep at the tip.
	for chunk in range(6):
		var first := chunk * 3
		var part := spine.slice(first, first + 4)
		var part_widths := widths.slice(first, first + 4)
		var tone := shallow.lerp(deep, chunk / 5.0)
		RootArt.ribbon(canvas, part, part_widths, tone.lightened(0.12), tone.darkened(0.15))

	# Horizontal ring creases.
	for index in range(2, spine.size() - 1, 3):
		var direction := (spine[index + 1] - spine[index - 1]).normalized()
		var across := direction.orthogonal()
		var half := widths[index] * 0.45
		canvas.draw_polyline(PackedVector2Array([
			spine[index] - across * half, spine[index] + direction * 1.4, spine[index] + across * half,
		]), Color(ink, color.a * 0.6), 1.0, true)

	# Skin highlight along the top.
	var top_light := PackedVector2Array()
	for index in range(spine.size()):
		var direction := (spine[mini(index + 1, spine.size() - 1)] - spine[maxi(index - 1, 0)]).normalized()
		top_light.append(spine[index] + direction.orthogonal() * widths[index] * 0.3)
	canvas.draw_polyline(top_light, Color(shallow.lightened(0.35), color.a * 0.45), 1.0, true)

	# Whiskers hang from the lower side.
	for step in range(4):
		var index := 2 + step * 4
		var direction := (spine[index + 1] - spine[index - 1]).normalized()
		var down := -direction.orthogonal()
		var start := spine[index] + down * widths[index] * 0.5
		var sway := sin(time * 1.1 + step) * 0.5
		canvas.draw_polyline(PackedVector2Array([
			start, start + down * 3.0 + direction * 1.5, start + down * 8.0 + direction * (3.0 + sway),
		]), Color(deep.lightened(0.1), color.a * 0.8), 1.0, true)

	canvas.draw_circle(spine[spine.size() - 1], 4.0, ink)
	canvas.draw_circle(spine[spine.size() - 1], 3.0, deep)

	canvas.draw_circle(Vector2.ZERO, 7.0, ink)
	canvas.draw_circle(Vector2.ZERO, 6.0, shallow)
	canvas.draw_circle(Vector2(2.4, -3.0), 2.6, shallow.lightened(0.12))
	canvas.draw_circle(Vector2(-2.6, 2.0), 2.2, shallow.darkened(0.15))


# Braided green vine with curling tendrils and swaying ivy leaves.
static func _draw_creeper(canvas: CanvasItem, color: Color, seed_value: int, time: float) -> void:
	var ink := Color(RootArt.BARK_DARK, color.a)
	var vine := color.lerp(RootArt.BARK, 0.08)
	vine.a = color.a
	var knots := PackedFloat32Array([0.0, -8.0, 2.0, -8.0, 0.0])

	var centre := PackedVector2Array()
	for index in range(41):
		var along := index * 3.0
		var section := mini(int(along / 30.0), 3)
		var fraction := (along - section * 30.0) / 30.0
		var eased := (1.0 - cos(PI * fraction)) * 0.5
		centre.append(Vector2(along, lerpf(knots[section], knots[section + 1], eased)))

	# Two strands that cross each other like a loose braid.
	var strand_a := PackedVector2Array()
	var strand_b := PackedVector2Array()
	for index in range(centre.size()):
		var weave := sin(centre[index].x * 0.2) * 2.6
		strand_a.append(centre[index] + Vector2(0, weave))
		strand_b.append(centre[index] - Vector2(0, weave))
	canvas.draw_polyline(strand_a, ink, 4.8, true)
	canvas.draw_polyline(strand_b, ink, 4.8, true)
	canvas.draw_polyline(strand_b, vine.darkened(0.2), 2.9, true)
	canvas.draw_polyline(strand_a, vine.lightened(0.05), 2.9, true)
	for end_point in [strand_a[0], strand_a[strand_a.size() - 1], strand_b[strand_b.size() - 1]]:
		canvas.draw_circle(end_point, 2.6, ink)
		canvas.draw_circle(end_point, 1.6, vine)

	# Tendrils curl from the vine, each ending in a little grip pad.
	for step in range(4):
		var index := int((18.0 + step * 30.0) / 3.0)
		var curl_centre := centre[index] + Vector2(0, -6.0)
		var curl := PackedVector2Array()
		for turn in range(16):
			var angle := PI * 0.5 + turn * 0.5 + sin(time * 0.8 + step) * 0.08
			curl.append(curl_centre + Vector2(cos(angle), sin(angle)) * 6.0 * (1.0 - turn / 18.0))
		canvas.draw_polyline(curl, Color(vine.lightened(0.25), color.a), 1.0, true)
		canvas.draw_circle(curl[curl.size() - 1], 1.4, Color(vine.darkened(0.35), color.a))

	# Ivy leaves, alternating above and below, swaying gently.
	var leaf_fill := Color(RootArt.SPROUT.lerp(color, 0.35), color.a)
	var ivy := PackedVector2Array([
		Vector2(0, 0), Vector2(2.6, -2.8), Vector2(6.0, -3.4), Vector2(8.6, -1.4),
		Vector2(9.2, 0.2), Vector2(7.2, 2.6), Vector2(4.0, 3.4), Vector2(1.8, 2.0),
	])
	for step in range(4):
		var index := int((12.0 + step * 30.0) / 3.0)
		var attach := centre[index]
		var side := -1.0 if step % 2 == 0 else 1.0
		var angle := (-PI * 0.5 + 0.6 if side < 0.0 else PI * 0.5 - 0.6) + sin(time * 0.9 + step) * 0.12
		var placed := PackedVector2Array()
		for point_index in range(ivy.size()):
			placed.append(attach + ivy[point_index].rotated(angle))
		canvas.draw_colored_polygon(placed, leaf_fill)
		canvas.draw_line(attach + Vector2(0.5, 0).rotated(angle), attach + Vector2(7.5, 0).rotated(angle),
			Color(vine.darkened(0.4), color.a * 0.8), 0.8, true)


# Blue-grey willow root: a bow that dips under, with hanging strands and falling teardrops.
static func _draw_weeper(canvas: CanvasItem, color: Color, seed_value: int, time: float) -> void:
	var wood := color.lerp(RootArt.BARK, 0.06).lightened(0.08)
	wood.a = color.a
	var ink := Color(RootArt.BARK_DARK, color.a)
	var tear := Color(0.75, 0.92, 0.98, color.a)

	# Shaded mass under the bough, so the drooping shape reads as a clump.
	var mass := PackedVector2Array()
	var mass_ink := PackedVector2Array()
	for index in range(12):
		var angle := TAU * index / 12.0
		var ring := Vector2(cos(angle) * 20.0, sin(angle) * 5.5)
		mass.append(Vector2(80, 12) + ring * (1.0 + RootArt.noise(seed_value, index) * 0.05))
		mass_ink.append(Vector2(80, 12) + ring * 1.15)
	canvas.draw_colored_polygon(RootArt.gnarl(mass_ink, seed_value, 0.8), Color(ink, color.a * 0.6))
	canvas.draw_colored_polygon(RootArt.gnarl(mass, seed_value + 3, 0.8), Color(wood.darkened(0.2), color.a * 0.85))

	var body := PackedVector2Array([
		Vector2(0, 0), Vector2(30, 0), Vector2(60, 0), Vector2(74, 4.5),
		Vector2(88, 8), Vector2(99, 4.5), Vector2(110, 0),
	])
	RootArt.limb(canvas, body, 10.0, 8.0, wood, 1.5)

	# Willow strands hang from the underside and sway slowly.
	for index in range(13):
		var along := 48.0 + index * 4.6 + RootArt.noise(seed_value, index) * 1.2
		var lift := 8.0 * sin(PI * clampf((along - 60.0) / 50.0, 0.0, 1.0))
		var anchor := Vector2(along, lift + 2.5)
		var length := 15.0 + 14.0 * clampf(1.0 - absf(along - 78.0) / 30.0, 0.0, 1.0) + RootArt.noise(seed_value, index + 40) * 3.0
		var sway := sin(time * 0.6 + index * 0.8) * 1.6
		var strand := RootArt.curve(anchor, anchor + Vector2(0.5, length * 0.45),
			anchor + Vector2(sway + 1.2, length), 6)
		canvas.draw_polyline(strand, Color(wood.lightened(0.12), color.a * 0.9), 1.3, true)
		if index % 3 == 0:
			var fall := fposmod(time * 0.45 + index * 0.23, 1.0)
			var drop := strand[strand.size() - 1] + Vector2(0, fall * 12.0)
			canvas.draw_circle(drop, 1.3, Color(tear, color.a * (1.0 - fall) * 0.9))

	canvas.draw_circle(Vector2.ZERO, 7.0, ink)
	canvas.draw_circle(Vector2.ZERO, 6.0, wood)
	canvas.draw_circle(Vector2(2.4, -3.0), 2.6, wood.lightened(0.12))
	canvas.draw_circle(Vector2(-2.6, 2.0), 2.2, wood.darkened(0.15))
