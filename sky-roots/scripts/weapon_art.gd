extends RefCounted

# Pixel-art weapons and effects. Everything is drawn as blocks on a 2 px grid,
# so it matches the sword and the leaf sprite.

const PIXEL := 2.0
const OUTLINE := Color("#08110f")
const WOOD := Color("#553637")
const WEB := Color("#f6b6cc")
const WEB_LIGHT := Color("#fde0ea")
const WEB_RIM := Color("#d56f98")
const GOLD := Color("#f0c879")
const GRIP := Color("#78533e")
const LASH := Color("#7a8a45")
const LASH_SHADE := Color("#56652f")
const LEAF_GREEN := Color("#b4d168")
const TIP := Color("#f3ffd0")
const FAN_RIBS := [-50.0, -30.0, -10.0, 10.0, 30.0, 50.0]
const PETAL_COLOURS: Array[Color] = [Color("#f29dbb"), Color("#f6b6cc"), Color("#fff1f5")]
const BROWN := Color("#7a4f32")
const BROWN_LIGHT := Color("#a8714a")
const BROWN_DARK := Color("#4d3020")
const PINE := Color("#4f7a3e")
const PINE_LIGHT := Color("#8fbf63")
const STRING := Color("#efe6d2")
const SAMARA := Color("#e8833a")
const SAMARA_GOLD := Color("#f7d98a")
const SAMARA_VEIN := Color("#b5562a")
const SEED := Color("#6b2e2a")
const SEED_LIGHT := Color("#94453a")
const SHAFT := Color("#4b3040")
const SHAFT_LIGHT := Color("#6a4658")
const THORN := Color("#4a2a4f")
const THORN_TIP := Color("#eadcf2")
const SPEAR_TIP := Color("#e8f0e0")
const LANCE_THORN := Color("#8a6a80")
const BOW_TUFT: Array[Vector2] = [Vector2(-2.0, 2.0), Vector2(-6.0, 0.0), Vector2(-4.0, 4.0)]
const BIRCH := Color("#f4efe2")
const BIRCH_SHADE := Color("#c9c2b0")
const BARK_DASH := Color("#4a423b")
const PEACH := Color("#e8b98a")
const PALM_A := Color("#45a864")
const PALM_B := Color("#237048")
const COCO_BASE := Color("#6b4427")
const COCO_LIGHT := Color("#8f6138")
const COCO_SHADE := Color("#45291a")
const COCO_FIBRE := Color("#a57a4c")
const CHAIN_B := Color("#b98a2e")
const BELL_LIGHT := Color("#f7dc83")
const BELL_BASE := Color("#e2b23c")
const BELL_SHADE := Color("#a8761f")
const BELL_DARK := Color("#7a5214")
const BELL_MARK := Color("#fff4c2")
const CLAPPER := Color("#6b4a18")
const LEAF_GOLD := Color("#f0bd33")
const LEAF_GOLD_LIGHT := Color("#ffe88c")
const MILK := Color("#fff6df")
const BARK_WARM := Color("#ffd9a0")


# Draws the weapon for a leaf's hand. reach is the distance from origin to the far end.
# bend runs -1 to 1: positive means the weapon is turning clockwise, and a whip lags behind it.
# drawn runs 0 to 1 and only matters for the bow: how far the string is pulled back.
# whip_tip is how many radians the loose end of a whip has curled, clockwise. open runs 0 to 1: a shut or open fan, or a
# lance held by its middle or its end. flourish runs 0 to 1 through a spin of that many turns.
static func draw(canvas: CanvasItem, weapon_id: String, origin: Vector2, direction: Vector2,
		reach: float, leaf_color: Color, bend: float, drawn := 0.0,
		whip_tip := 0.0, open := 1.0, flourish := 1.0, turns := 0.0) -> void:
	match weapon_id:
		"fan":
			_fan(canvas, origin, direction, reach, leaf_color, open, flourish, turns)
		"switch":
			_switch(canvas, origin, direction, reach, leaf_color, bend, whip_tip)
		"bow":
			_bow(canvas, origin, direction, reach, leaf_color, drawn)
		"samara":
			_samara_blade(canvas, origin, direction, reach, leaf_color)
		"hammer":
			_hammer(canvas, origin, direction, reach, leaf_color)
		"lance":
			_lance(canvas, origin, direction, reach, leaf_color, open)
		"daggers":
			_daggers(canvas, origin, direction, reach, leaf_color, open, flourish, turns)
		"coconut":
			_sling(canvas, origin, direction, reach, leaf_color, bend)
		"flail":
			_flail(canvas, origin, direction, reach, leaf_color, bend, whip_tip)
		_:
			_sword(canvas, origin, direction, reach, leaf_color)


# A rolling gust of cherry petals that circles the centre and trails streaks behind it.
static func gust(canvas: CanvasItem, center: Vector2, direction: Vector2, age: float,
		radius: float, fade: float) -> void:
	if fade <= 0.0:
		return
	var base := direction.angle()
	for i in range(14):
		# Spread the petals over distances using a golden-ratio step so they do not bunch up.
		var ring := 0.45 + 0.55 * fposmod(float(i) * 0.618, 1.0)
		var angle := float(i) * TAU / 14.0 + age * (2.0 + 0.3 * float(i % 3))
		var local := Vector2(cos(angle) * radius * ring, sin(angle) * radius * ring * 0.6).rotated(base)
		_petal(canvas, center + local, angle + age, 2 + i % 3, _fade(PETAL_COLOURS[i % 3], fade))
	for k in range(3):
		_streak(canvas, center, direction, radius, k, age, fade)


# A petal explosion: a ring of petals flies out to radius while fading.
static func burst(canvas: CanvasItem, center: Vector2, radius: float, progress: float) -> void:
	if progress >= 1.0:
		return
	# Ease out, so the petals fly fast at first and slow near the edge.
	var eased := 1.0 - pow(1.0 - progress, 3.0)
	var fade := 1.0 - progress
	var reach := radius * eased
	for i in range(20):
		var angle := float(i) * TAU / 20.0
		_petal(canvas, center + Vector2.from_angle(angle) * reach, angle, 2 + i % 3,
				_fade(PETAL_COLOURS[i % 3], fade))
	canvas.draw_arc(center, reach, 0.0, TAU, 32, _fade(WEB, fade * 0.7), PIXEL)


# Willow strands that reach out to radius, then pull back to tip as progress runs 0 to 1.
static func gather(canvas: CanvasItem, center: Vector2, radius: float, tip: float, progress: float) -> void:
	var reach := lerpf(radius, tip, progress)
	var fade := 1.0 - progress * 0.8
	for i in range(12):
		var angle := float(i) * TAU / 12.0
		var bow := radius * 0.2 * (1.0 if i % 2 == 0 else -1.0)
		_strand(canvas, center, angle, reach, bow, fade)


static func _sword(canvas: CanvasItem, origin: Vector2, direction: Vector2, reach: float, leaf_color: Color) -> void:
	var tip := snappedf(reach, PIXEL)
	var blade := Color("#dce8df")
	var parts: Array = [
		[Rect2(6.0, -3.0, 4.0, 6.0), GOLD],
		[Rect2(10.0, -2.0, 10.0, 4.0), GRIP],
		[Rect2(20.0, -8.0, 4.0, 16.0), GOLD],
		[Rect2(24.0, -4.0, tip - 30.0, 8.0), blade],
		[Rect2(tip - 6.0, -2.0, 4.0, 4.0), blade],
		[Rect2(tip - 2.0, -2.0, 2.0, 2.0), blade],
	]
	canvas.draw_set_transform(origin, direction.angle())
	for part in parts:
		canvas.draw_rect((part[0] as Rect2).grow(PIXEL), OUTLINE)
	for part in parts:
		canvas.draw_rect(part[0], part[1])
	canvas.draw_rect(Rect2(24.0, -2.0, tip - 30.0, 2.0), Color.WHITE)
	canvas.draw_rect(Rect2(24.0, 2.0, tip - 30.0, 2.0), Color("#9fb4ac"))
	_hand(canvas, leaf_color)
	canvas.draw_set_transform(Vector2.ZERO)


# A folding war fan, pivoting in the hand. It is a slim stick while shut. When it opens, it
# twirls around its pivot, held a little further out so the whole spin can be seen.
static func _fan(canvas: CanvasItem, origin: Vector2, direction: Vector2, reach: float, leaf_color: Color,
		open: float, flourish: float, turns: float) -> void:
	var held_out := direction * 16.0 * sin(clampf(flourish, 0.0, 1.0) * PI)
	var spin := TAU * turns * ease(clampf(flourish, 0.0, 1.0), 0.6)
	canvas.draw_set_transform(origin + held_out, direction.angle() + spin)
	if open < 0.35:
		_shut_fan(canvas, reach)
	else:
		_open_fan(canvas, reach, open)
	canvas.draw_rect(Rect2(-4.0, -4.0, 8.0, 8.0), OUTLINE)
	canvas.draw_rect(Rect2(-2.0, -2.0, 4.0, 4.0), GOLD)
	# Held at the pivot, so the hand does not cover the web.
	canvas.draw_set_transform(origin + held_out - direction * 6.0, direction.angle())
	_hand(canvas, leaf_color)
	canvas.draw_set_transform(Vector2.ZERO)


static func _shut_fan(canvas: CanvasItem, reach: float) -> void:
	var web := reach * 0.45
	canvas.draw_rect(Rect2(0.0, -3.0, reach, 6.0).grow(PIXEL), OUTLINE)
	canvas.draw_rect(Rect2(0.0, -3.0, reach, 6.0), WOOD)
	canvas.draw_rect(Rect2(web, -1.0, reach - web, 2.0), WEB)
	canvas.draw_rect(Rect2(reach - 4.0, -3.0, 4.0, 6.0), WEB_RIM)
	canvas.draw_rect(Rect2(web - 2.0, -3.0, 2.0, 6.0), GOLD)


# Each wedge is a scalloped web built from sectors; the corners are snapped so the edges
# stay pixel-hard.
static func _open_fan(canvas: CanvasItem, reach: float, open: float) -> void:
	var span := deg_to_rad(50.0) * open
	_sector(canvas, -span - 0.06, span + 0.06, 0.0, reach + PIXEL, 0.0, OUTLINE)
	_sector(canvas, -span, span, 0.0, reach * 0.45, 0.0, WOOD)
	for i in range(FAN_RIBS.size() - 1):
		var a0 := deg_to_rad(FAN_RIBS[i]) * open
		var a1 := deg_to_rad(FAN_RIBS[i + 1]) * open
		_sector(canvas, a0, a1, reach * 0.45, reach, 3.0, WEB)
		_sector(canvas, a0, a1, reach * 0.45, reach * 0.62, 0.0, WEB_LIGHT)
		_sector(canvas, a0, a1, reach - 6.0, reach, 3.0, WEB_RIM)
	for rib in FAN_RIBS:
		var tip := (Vector2.from_angle(deg_to_rad(rib) * open) * reach).snapped(Vector2(PIXEL, PIXEL))
		canvas.draw_line(Vector2.ZERO, tip, WOOD, PIXEL)


# A willow-branch whip: a short wrapped grip and a tapering lash with leaves and a bright tip.
static func _switch(canvas: CanvasItem, origin: Vector2, direction: Vector2, reach: float,
		leaf_color: Color, bend: float, whip_tip: float) -> void:
	canvas.draw_set_transform(origin, direction.angle())
	var grip := Rect2(6.0, -2.0, 16.0, 4.0)
	canvas.draw_rect(grip.grow(PIXEL), OUTLINE)
	canvas.draw_rect(grip, GRIP)
	canvas.draw_rect(Rect2(12.0, -2.0, 2.0, 4.0), GOLD)
	canvas.draw_rect(Rect2(18.0, -2.0, 2.0, 4.0), GOLD)
	_lash(canvas, reach, bend, whip_tip)
	_hand(canvas, leaf_color)
	canvas.draw_set_transform(Vector2.ZERO)


static func _lash(canvas: CanvasItem, reach: float, bend: float, whip_tip: float) -> void:
	var points := _lash_points(reach - 22.0, bend, whip_tip)
	var last := points.size() - 1
	for s in range(last + 1):
		var w := lerpf(5.0, 2.0, float(s) / last)
		canvas.draw_rect(_lash_block(points[s], w + PIXEL * 2.0), OUTLINE)
	for s in range(last + 1):
		var w := roundf(lerpf(5.0, 2.0, float(s) / last))
		var block := _lash_block(points[s], w)
		canvas.draw_rect(block, TIP if s > last - 5 else LASH)
		canvas.draw_rect(Rect2(block.position + Vector2(0.0, w - PIXEL), Vector2(w, PIXEL)), LASH_SHADE)
	# Small leaves alternate sides along the lash.
	for k in range(4):
		var s := int((0.25 + 0.17 * k) * last)
		var out := (points[s + 1] - points[s - 1]).orthogonal().normalized() * (4.0 if k % 2 == 0 else -4.0)
		canvas.draw_rect(Rect2((points[s] + out).snapped(Vector2(PIXEL, PIXEL)), Vector2(4.0, 2.0)), LEAF_GREEN)


static func _lash_block(at: Vector2, size: float) -> Rect2:
	return Rect2(at.snapped(Vector2(PIXEL, PIXEL)) - Vector2.ONE * size * 0.5, Vector2.ONE * size)


# The lash in weapon space, walked from the grip to the tip, so it keeps its length however it
# curls. It turns against bend along its whole length, and by whip_tip radians near its end.
static func _lash_points(length: float, bend: float, whip_tip: float) -> PackedVector2Array:
	var steps := maxi(int(length / 1.5), 8)
	var points := PackedVector2Array()
	var at := Vector2(22.0, 0.0)
	for s in range(steps + 1):
		points.append(at)
		var t := float(s) / steps
		var heading := -bend * 0.7 * t + whip_tip * pow(t, 2.5) + 0.3 * t * cos(t * 5.0)
		at += Vector2.from_angle(heading) * length / steps
	return points


static func _hand(canvas: CanvasItem, leaf_color: Color) -> void:
	var hand := Rect2(10.0, -4.0, 8.0, 8.0)
	canvas.draw_rect(hand.grow(PIXEL), OUTLINE)
	canvas.draw_rect(hand, leaf_color)
	canvas.draw_rect(Rect2(10.0, 0.0, 8.0, 4.0), leaf_color.darkened(0.18))


# One wedge or band between two angles and two radii. dip pulls the outer edge in at its
# middle, which gives the scalloped look. Points are snapped to the 2 px grid.
static func _sector(canvas: CanvasItem, a0: float, a1: float, inner: float, outer: float,
		dip: float, colour: Color) -> void:
	var steps := 6
	var points := PackedVector2Array()
	for s in range(steps + 1):
		var t := float(s) / steps
		points.append(Vector2.from_angle(lerpf(a0, a1, t)) * (outer - dip * sin(t * PI)))
	if inner <= 0.0:
		points.append(Vector2.ZERO)
	else:
		for s in range(steps, -1, -1):
			points.append(Vector2.from_angle(lerpf(a0, a1, float(s) / steps)) * inner)
	for i in range(points.size()):
		points[i] = points[i].snapped(Vector2(PIXEL, PIXEL))
	# While a fan opens, a wedge can be too thin to leave a shape on the grid.
	if not Geometry2D.triangulate_polygon(points).is_empty():
		canvas.draw_colored_polygon(points, colour)


# A notched petal, pointing along angle. blocks (2 to 4) sets its size.
static func _petal(canvas: CanvasItem, at: Vector2, angle: float, blocks: int, colour: Color) -> void:
	var long := PIXEL * blocks
	canvas.draw_set_transform(at.snapped(Vector2(PIXEL, PIXEL)), angle)
	canvas.draw_rect(Rect2(-long * 0.5, -PIXEL, long, PIXEL * 2.0), colour)
	canvas.draw_rect(Rect2(-long * 0.5 - PIXEL, -PIXEL * 0.5, PIXEL, PIXEL), colour.darkened(0.2))
	canvas.draw_rect(Rect2(long * 0.5, -PIXEL * 1.5, PIXEL, PIXEL), colour)
	canvas.draw_rect(Rect2(long * 0.5, PIXEL * 0.5, PIXEL, PIXEL), colour)
	canvas.draw_set_transform(Vector2.ZERO)


static func _streak(canvas: CanvasItem, center: Vector2, direction: Vector2, radius: float,
		k: int, age: float, fade: float) -> void:
	var perp := direction.orthogonal()
	var colour := _fade(WEB, 0.6 * fade)
	for j in range(6):
		var t := float(j) / 5.0
		var along := -direction * radius * (0.7 + 0.9 * t)
		var side := perp * sin(t * PI + age + float(k)) * radius * 0.25
		_block(canvas, center + along + side, colour)


static func _strand(canvas: CanvasItem, center: Vector2, angle: float, reach: float,
		bow: float, fade: float) -> void:
	var forward := Vector2.from_angle(angle)
	var side := forward.orthogonal()
	var path := PackedVector2Array()
	for j in range(11):
		var t := lerpf(0.12, 1.0, float(j) / 10.0)
		path.append((center + forward * reach * t + side * sin(t * PI) * bow).snapped(Vector2(PIXEL, PIXEL)))
	canvas.draw_polyline(path, _fade(OUTLINE, 0.55 * fade), PIXEL * 3.0)
	canvas.draw_polyline(path, _fade(LASH, fade), PIXEL * 1.5)
	for j in range(3, 11, 2):
		var out := side * (4.0 if j % 4 == 3 else -4.0)
		canvas.draw_line(path[j], path[j] + out - forward * 5.0, _fade(LEAF_GREEN, fade), PIXEL * 1.5)
	canvas.draw_rect(Rect2(path[10] - Vector2.ONE * PIXEL, Vector2.ONE * PIXEL * 2.0), _fade(TIP, fade))


static func _block(canvas: CanvasItem, at: Vector2, colour: Color) -> void:
	canvas.draw_rect(Rect2(at.snapped(Vector2(PIXEL, PIXEL)), Vector2(PIXEL, PIXEL)), colour)


static func _fade(colour: Color, alpha: float) -> Color:
	return Color(colour.r, colour.g, colour.b, colour.a * alpha)


# A short wooden bow held at its middle. The belly bows towards the enemy; the string runs
# from tip to tip and is pulled back towards the leaf as drawn grows.
static func _bow(canvas: CanvasItem, origin: Vector2, direction: Vector2, reach: float,
		leaf_color: Color, drawn: float) -> void:
	var belly := _bow_belly(reach)
	var string_x := lerpf(12.0, -4.0, clampf(drawn, 0.0, 1.0))
	var riser := Rect2(14.0, -3.0, 12.0, 6.0)
	canvas.draw_set_transform(origin, direction.angle())
	canvas.draw_rect(riser.grow(PIXEL), OUTLINE)
	for p: Vector2 in belly:
		canvas.draw_rect(Rect2(p - Vector2.ONE * 2.0, Vector2.ONE * 4.0).grow(PIXEL), OUTLINE)
	for side: float in [-1.0, 1.0]:
		for off in BOW_TUFT:
			var at := Vector2(12.0, 28.0 * side) + Vector2(off.x, off.y * side)
			canvas.draw_rect(Rect2(at - Vector2.ONE * 2.0, Vector2.ONE * 4.0).grow(PIXEL), OUTLINE)
	canvas.draw_rect(riser, BROWN_DARK)
	for p: Vector2 in belly:
		canvas.draw_rect(Rect2(p - Vector2.ONE * 2.0, Vector2.ONE * 4.0), BROWN)
	for p: Vector2 in belly:
		if p.y < 0.0:
			canvas.draw_rect(Rect2(p - Vector2(2.0, 2.0), Vector2(4.0, 2.0)), BROWN_LIGHT)
	for side: float in [-1.0, 1.0]:
		for off in BOW_TUFT:
			var at := Vector2(12.0, 28.0 * side) + Vector2(off.x, off.y * side)
			canvas.draw_rect(Rect2(at - Vector2.ONE * 2.0, Vector2.ONE * 4.0), PINE)
	canvas.draw_polyline(PackedVector2Array([Vector2(12.0, -28.0), Vector2(string_x, 0.0),
			Vector2(12.0, 28.0)]), STRING, PIXEL)
	if drawn > 0.05:
		var nock := Vector2(string_x, 0.0)
		var arrow_tip := Vector2(reach + 2.0, 0.0)
		canvas.draw_line(nock, arrow_tip, OUTLINE, PIXEL * 3.0)
		canvas.draw_line(nock, arrow_tip, PINE_LIGHT, PIXEL)
		canvas.draw_rect(Rect2(string_x - 4.0, -3.0, 6.0, 6.0), PINE)
		canvas.draw_rect(Rect2(arrow_tip.x - 2.0, -2.0, 4.0, 4.0), TIP)
	_hand(canvas, leaf_color)
	canvas.draw_set_transform(Vector2.ZERO)


# Belly centreline in weapon space: the middle is at reach - 14, the tips sweep back to x 12.
static func _bow_belly(reach: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var mid := reach - 14.0
	for s in range(15):
		var t := -1.0 + 2.0 * float(s) / 14.0
		var x := lerpf(12.0, mid, 1.0 - t * t)
		points.append(Vector2(x, 28.0 * t).snapped(Vector2(PIXEL, PIXEL)))
	return points


# A maple seed held like a short broad blade: a round seed at the hand, then one papery wing.
static func _samara_blade(canvas: CanvasItem, origin: Vector2, direction: Vector2,
		reach: float, leaf_color: Color) -> void:
	canvas.draw_set_transform(origin, direction.angle())
	canvas.draw_colored_polygon(_samara_wing(24.0, reach, PIXEL), OUTLINE)
	canvas.draw_colored_polygon(_ellipse(Vector2(24.0, 0.0), 8.0, 8.0, 10), OUTLINE)
	canvas.draw_colored_polygon(_samara_wing(24.0, reach, 0.0), SAMARA)
	# Veins leave the thick back of the wing and bend towards its papery edge.
	for k in range(4):
		var x := lerpf(30.0, reach - 14.0, float(k) / 3.0)
		canvas.draw_line(Vector2(x, -4.0), Vector2(x + 9.0, 4.0 + 1.5 * k), SAMARA_GOLD, PIXEL)
	canvas.draw_rect(Rect2(26.0, -6.0, reach - 32.0, 4.0), SAMARA_VEIN)
	canvas.draw_colored_polygon(_ellipse(Vector2(24.0, 0.0), 6.0, 6.0, 10), SEED)
	canvas.draw_rect(Rect2(22.0, -4.0, 4.0, 2.0), SEED_LIGHT)
	_hand(canvas, leaf_color)
	canvas.draw_set_transform(Vector2.ZERO)


# The wing of a maple seed: a straight back on one side and a rounded, papery edge on the
# other that is widest near the far end. It starts at x and ends at tip.
static func _samara_wing(x: float, tip: float, pad: float) -> PackedVector2Array:
	var long := tip - x
	return PackedVector2Array([
		Vector2(x, -6.0 - pad), Vector2(tip - 6.0, -6.0 - pad), Vector2(tip + pad, -2.0),
		Vector2(tip + pad, 4.0), Vector2(tip - 4.0, 10.0 + pad), Vector2(x + long * 0.62, 12.0 + pad),
		Vector2(x + long * 0.3, 7.0 + pad), Vector2(x, 3.0 + pad),
	])


# A heavy burl maul: a thick handle and a lumpy knobbly head with a ring grain and a sprout.
static func _hammer(canvas: CanvasItem, origin: Vector2, direction: Vector2, reach: float,
		leaf_color: Color) -> void:
	var head_x := reach - 26.0
	var handle := Rect2(6.0, -3.0, head_x + 2.0 - 6.0, 6.0)
	var sprout_stem := Rect2(reach - 15.0, -22.0, 2.0, 4.0)
	var sprout_leaf := Rect2(reach - 17.0, -24.0, 4.0, 2.0)
	canvas.draw_set_transform(origin, direction.angle())
	canvas.draw_rect(handle.grow(PIXEL), OUTLINE)
	canvas.draw_colored_polygon(_maul_points(head_x, reach, PIXEL), OUTLINE)
	canvas.draw_rect(sprout_stem.grow(PIXEL), OUTLINE)
	canvas.draw_rect(sprout_leaf.grow(PIXEL), OUTLINE)
	canvas.draw_rect(handle, BROWN)
	canvas.draw_rect(Rect2(handle.position.x, handle.position.y, handle.size.x, 2.0), BROWN_LIGHT)
	canvas.draw_colored_polygon(_maul_points(head_x, reach, 0.0), BROWN)
	canvas.draw_rect(Rect2(head_x + 4.0, -18.0, reach - head_x - 8.0, 6.0), BROWN_LIGHT)
	canvas.draw_rect(Rect2(head_x + 4.0, 12.0, reach - head_x - 8.0, 6.0), BROWN_DARK)
	canvas.draw_arc(Vector2(reach - 13.0, 0.0), 6.0, 0.0, TAU, 16, BROWN_DARK, PIXEL)
	canvas.draw_rect(sprout_stem, PINE)
	canvas.draw_rect(sprout_leaf, PINE_LIGHT)
	_hand(canvas, leaf_color)
	canvas.draw_set_transform(Vector2.ZERO)


# Head outline, with its corners knocked off so it looks lumpy. pad grows it on every side.
static func _maul_points(head_x: float, reach: float, pad: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(head_x + 4.0, -18.0 - pad), Vector2(reach - 4.0, -18.0 - pad),
		Vector2(reach + pad, -14.0), Vector2(reach + pad, 14.0),
		Vector2(reach - 4.0, 18.0 + pad), Vector2(head_x + 4.0, 18.0 + pad),
		Vector2(head_x - pad, 12.0), Vector2(head_x - pad, -12.0),
	])


# A long blackthorn spear: a slightly crooked dark shaft with thorns, then a pale tapering tip.
static func _lance(canvas: CanvasItem, origin: Vector2, direction: Vector2, reach: float,
		leaf_color: Color, open: float) -> void:
	var shaft_end := reach - 16.0
	var segments: Array[Rect2] = []
	for k in range(9):
		var x := 4.0 + 8.0 * float(k)
		if x >= shaft_end:
			break
		var y := _shaft_offset(k)
		segments.append(Rect2(x, y - 2.0, 8.0, 4.0))
	# Held by its middle, the back half of the shaft sticks out behind the hand.
	var slide := (reach * 0.5 - 14.0) * (1.0 - open)
	canvas.draw_set_transform(origin - direction * slide, direction.angle())
	for seg in segments:
		canvas.draw_rect(seg.grow(PIXEL), OUTLINE)
	var tip := PackedVector2Array([Vector2(shaft_end - 2.0, -5.0), Vector2(reach - 10.0, -4.0),
			Vector2(reach + 2.0, 0.0), Vector2(reach - 10.0, 4.0), Vector2(shaft_end - 2.0, 5.0)])
	canvas.draw_colored_polygon(tip, OUTLINE)
	var blossom := Rect2(shaft_end - 10.0, -8.0, 4.0, 4.0)
	canvas.draw_rect(blossom.grow(PIXEL), OUTLINE)
	for seg in segments:
		canvas.draw_rect(seg, SHAFT)
	for seg in segments:
		canvas.draw_rect(Rect2(seg.position.x, seg.position.y, seg.size.x, 2.0), SHAFT_LIGHT)
	# Four thorns, alternating sides, pointing back towards the hand.
	var side := 1.0
	for k in [1, 3, 4, 6]:
		var x := 4.0 + 8.0 * float(k)
		var y := _shaft_offset(k)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(x + 4.0, y + side * 2.0),
				Vector2(x - 4.0, y + side * 6.0), Vector2(x - 2.0, y + side * 2.0)]), LANCE_THORN)
		side = -side
	canvas.draw_colored_polygon(tip, SPEAR_TIP)
	canvas.draw_line(Vector2(shaft_end - 2.0, -2.0), Vector2(reach - 2.0, -1.0), TIP, PIXEL)
	canvas.draw_rect(blossom, Color.WHITE)
	canvas.draw_rect(Rect2(shaft_end - 8.0, -6.0, 2.0, 2.0), GOLD)
	canvas.draw_set_transform(origin, direction.angle())
	_hand(canvas, leaf_color)
	canvas.draw_set_transform(Vector2.ZERO)


# Sideways offset of lance shaft segment k: a few segments step by 2 px, which makes it crooked.
static func _shaft_offset(k: int) -> float:
	return 2.0 * roundf(sin(float(k) * 1.1))


# A pine needle arrow, a shot from the bow or a sharper one from a lance.
static func shot(canvas: CanvasItem, look: String, center: Vector2, direction: Vector2, age: float,
		radius: float, fade: float) -> void:
	if fade <= 0.0:
		return
	match look:
		"petals":
			gust(canvas, center, direction, age, radius, fade)
		"needle":
			_needle_shot(canvas, center, direction, 18.0, 4.0, fade, false)
		"long_needle":
			_needle_shot(canvas, center, direction, 30.0, 6.0, fade, true)
		"samara":
			_samara_shot(canvas, center, age, radius, fade)
		"coconut", "big_coconut":
			_coconut_shot(canvas, center, age, radius, fade)


static func _needle_shot(canvas: CanvasItem, center: Vector2, direction: Vector2, length: float,
		thick: float, fade: float, long: bool) -> void:
	var half := length * 0.5
	var streak := length * (1.6 if long else 1.0)
	var body := PINE_LIGHT if long else PINE
	canvas.draw_set_transform(center, direction.angle())
	for k in range(2):
		var y := (float(k) * 2.0 - 1.0) * (thick * 0.5 + 2.0)
		canvas.draw_line(Vector2(-half - 2.0, y), Vector2(-half - streak, y),
				_fade(Color(PINE_LIGHT, 0.45), fade), PIXEL)
	canvas.draw_rect(Rect2(-half, -thick * 0.5, length, thick).grow(PIXEL), _fade(OUTLINE, fade))
	var tuft := [Rect2(-half - 4.0, -thick * 0.5 - 2.0, 4.0, 2.0), Rect2(-half - 4.0, thick * 0.5, 4.0, 2.0)]
	if long:
		for block: Rect2 in tuft:
			canvas.draw_rect(block.grow(PIXEL), _fade(OUTLINE, fade))
	canvas.draw_rect(Rect2(-half, -thick * 0.5, length, thick), _fade(body, fade))
	if long:
		for block: Rect2 in tuft:
			canvas.draw_rect(block, _fade(PINE, fade))
	canvas.draw_rect(Rect2(half - 4.0, -thick * 0.5, 4.0, thick), _fade(TIP, fade))
	canvas.draw_set_transform(Vector2.ZERO)


# A maple seed seen from above, spinning, with a faint orange blur arc behind it.
static func _samara_shot(canvas: CanvasItem, center: Vector2, age: float, radius: float,
		fade: float) -> void:
	var spin := age * 22.0
	canvas.draw_set_transform(center, spin)
	# The seed is at one end and the wing's far end at the other, turning about the middle.
	canvas.draw_colored_polygon(_samara_wing(-radius, radius, PIXEL), _fade(OUTLINE, fade))
	canvas.draw_colored_polygon(_samara_wing(-radius, radius, 0.0), _fade(SAMARA, fade))
	canvas.draw_rect(Rect2(-radius, -6.0, radius * 2.0 - 6.0, 4.0), _fade(SAMARA_VEIN, fade))
	canvas.draw_line(Vector2(0.0, -2.0), Vector2(radius * 0.5, 7.0), _fade(SAMARA_GOLD, fade), PIXEL)
	canvas.draw_colored_polygon(_ellipse(Vector2(-radius, 0.0), 8.0, 8.0, 10), _fade(OUTLINE, fade))
	canvas.draw_colored_polygon(_ellipse(Vector2(-radius, 0.0), 6.0, 6.0, 10), _fade(SEED, fade))
	canvas.draw_set_transform(Vector2.ZERO)
	for side: float in [0.0, PI]:
		canvas.draw_arc(center, radius + 4.0, spin + side - 1.3, spin + side - 0.3, 8, _fade(Color(SAMARA_GOLD, 0.5), fade), PIXEL * 1.5)


# The hammer hits the ground: a shock ring as wide as the hit, cracks and clods of earth.
static func slam(canvas: CanvasItem, center: Vector2, radius: float, progress: float) -> void:
	if progress >= 1.0:
		return
	var eased := 1.0 - pow(1.0 - progress, 3.0)
	var fade := 1.0 - progress
	var ring := lerpf(radius * 0.4, radius, eased)
	canvas.draw_circle(center, ring, _fade(BROWN_DARK, 0.35 * fade))
	canvas.draw_arc(center, ring, 0.0, TAU, 40, _fade(OUTLINE, 0.6 * fade), PIXEL * 4.0)
	canvas.draw_arc(center, ring, 0.0, TAU, 40, _fade(BROWN_LIGHT, fade), PIXEL * 2.0)
	for i in range(8):
		var dir := Vector2.from_angle(float(i) * TAU / 8.0 + 0.2)
		canvas.draw_line(center + dir * radius * 0.2, center + dir * radius * (0.2 + 0.5 * eased),
				_fade(OUTLINE, fade), PIXEL * 1.5)
	for i in range(12):
		var angle := float(i) * TAU / 12.0 + 0.3
		var dist := radius * (0.55 + 0.5 * fposmod(float(i) * 0.618, 1.0)) * eased
		var hop := sin(progress * PI) * radius * 0.3
		var at := center + Vector2(cos(angle) * dist, sin(angle) * dist) - Vector2(0.0, hop)
		var clod := Rect2(at.snapped(Vector2(PIXEL, PIXEL)) - Vector2.ONE * 2.0, Vector2.ONE * 4.0)
		canvas.draw_rect(clod.grow(PIXEL), _fade(OUTLINE, fade))
		canvas.draw_rect(clod, _fade(BROWN_LIGHT, fade))


# Fourteen dark thorns shoot out from the centre to radius, each with a pale tip.
static func thorns(canvas: CanvasItem, center: Vector2, radius: float, progress: float) -> void:
	if progress >= 1.0:
		return
	var eased := 1.0 - pow(1.0 - progress, 3.0)
	var fade := 1.0 - progress
	for i in range(14):
		var dir := Vector2.from_angle(float(i) * TAU / 14.0)
		var tip := center + dir * lerpf(radius * 0.3, radius, eased)
		canvas.draw_set_transform(tip, dir.angle())
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(-18.0, -3.0), Vector2(1.0, 0.0),
				Vector2(-18.0, 3.0)]), _fade(OUTLINE, fade))
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(-16.0, -1.5), Vector2(0.0, 0.0),
				Vector2(-16.0, 1.5)]), _fade(THORN, fade))
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(-6.0, -1.0), Vector2(0.0, 0.0),
				Vector2(-6.0, 1.0)]), _fade(THORN_TIP, fade))
	canvas.draw_set_transform(Vector2.ZERO)


# Six curved bark plates in a ring round the leaf. They turn slowly and blink in the last second.
static func bark_shell(canvas: CanvasItem, center: Vector2, radius: float, time_left: float) -> void:
	var alpha := 0.45 if (time_left < 1.0 and fmod(time_left * 8.0, 2.0) < 1.0) else 1.0
	var turn := time_left * 0.8
	for i in range(6):
		var a0 := turn + float(i) * TAU / 6.0 + 0.15
		var a1 := turn + float(i + 1) * TAU / 6.0 - 0.15
		canvas.draw_colored_polygon(_arc_band(center, radius - 3.0 - PIXEL, radius + 3.0 + PIXEL, a0, a1),
				_fade(OUTLINE, alpha))
	for i in range(6):
		var a0 := turn + float(i) * TAU / 6.0 + 0.15
		var a1 := turn + float(i + 1) * TAU / 6.0 - 0.15
		canvas.draw_colored_polygon(_arc_band(center, radius - 3.0, radius + 3.0, a0, a1), _fade(BROWN, alpha))
		# An arc, because a band this thin folds flat when it is snapped to the grid.
		canvas.draw_arc(center, radius + 2.0, a0, a1, 6, _fade(BROWN_LIGHT, alpha), PIXEL)


# A band between two radii over an angle range, snapped to the 2 px grid.
static func _arc_band(center: Vector2, inner: float, outer: float, a0: float, a1: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for s in range(5):
		var a := lerpf(a0, a1, float(s) / 4.0)
		points.append((center + Vector2.from_angle(a) * outer).snapped(Vector2(PIXEL, PIXEL)))
	for s in range(4, -1, -1):
		var a := lerpf(a0, a1, float(s) / 4.0)
		points.append((center + Vector2.from_angle(a) * inner).snapped(Vector2(PIXEL, PIXEL)))
	return points


# An ellipse with a few sides, snapped to the 2 px grid.
static func _ellipse(center: Vector2, rx: float, ry: float, steps: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for s in range(steps):
		var a := float(s) * TAU / float(steps)
		points.append((center + Vector2(cos(a) * rx, sin(a) * ry)).snapped(Vector2(PIXEL, PIXEL)))
	return points


# Two slim paper-birch blades, one in each hand. open runs 0 to 1: the second blade is held back
# in reverse grip, or both point forward side by side. The flourish spins them; the second turns the other way.
static func _daggers(canvas: CanvasItem, origin: Vector2, direction: Vector2, reach: float,
		leaf_color: Color, open: float, flourish: float, turns: float) -> void:
	var spin := TAU * turns * ease(clampf(flourish, 0.0, 1.0), 0.6)
	var main_angle := direction.angle() + spin
	var second_origin := origin + direction.orthogonal() * lerpf(10.0, 12.0, open)
	var second_angle := direction.angle() + lerpf(2.5, 0.0, open) - spin
	var second_len := snappedf(reach * lerpf(0.8, 1.0, open), PIXEL)
	_dagger_blade(canvas, second_origin, second_angle, second_len)
	_dagger_blade(canvas, origin, main_angle, snappedf(reach, PIXEL))
	canvas.draw_set_transform(origin, main_angle)
	_hand(canvas, leaf_color)
	canvas.draw_set_transform(second_origin, second_angle)
	_dagger_hand(canvas, leaf_color)
	canvas.draw_set_transform(Vector2.ZERO)


# One birch blade from its grip: a dark wrapped grip, gold pommel and guard, then a leaf-shaped blade.
static func _dagger_blade(canvas: CanvasItem, origin: Vector2, angle: float, length: float) -> void:
	var grip := Rect2(4.0, -2.0, 10.0, 4.0)
	var pommel := Rect2(2.0, -2.0, 4.0, 4.0)
	var guard := Rect2(12.0, -5.0, 4.0, 10.0)
	var body := Rect2(16.0, -4.0, length - 24.0, 8.0)
	var point := Rect2(length - 8.0, -3.0, 6.0, 6.0)
	var tip := Rect2(length - 2.0, -1.0, 2.0, 2.0)
	var parts: Array[Rect2] = [grip, pommel, guard, body, point, tip]
	canvas.draw_set_transform(origin, angle)
	for part in parts:
		canvas.draw_rect(part.grow(PIXEL), OUTLINE)
	canvas.draw_rect(grip, GRIP)
	canvas.draw_rect(pommel, GOLD)
	canvas.draw_rect(guard, GOLD)
	canvas.draw_rect(body, BIRCH)
	canvas.draw_rect(Rect2(body.position.x, 0.0, body.size.x, 2.0), BIRCH_SHADE)
	canvas.draw_rect(Rect2(body.position.x, 2.0, body.size.x, 2.0), PEACH)
	canvas.draw_rect(point, BIRCH)
	canvas.draw_rect(tip, BIRCH)
	# Three short dark bark dashes across the blade: [position along body 0-1, width].
	var dashes := [[0.12, 4.0], [0.45, 6.0], [0.75, 4.0]]
	for dash in dashes:
		var dash_x := snappedf(body.position.x + body.size.x * float(dash[0]), PIXEL)
		canvas.draw_rect(Rect2(dash_x, -2.0, float(dash[1]), 2.0), BARK_DASH)


# The small hand at the reverse grip of the second blade.
static func _dagger_hand(canvas: CanvasItem, leaf_color: Color) -> void:
	var hand := Rect2(6.0, -4.0, 8.0, 8.0)
	canvas.draw_rect(hand.grow(PIXEL), OUTLINE)
	canvas.draw_rect(hand, leaf_color)


# A plaited palm-leaf sling with a coconut in its cup. bend makes the cup trail behind the turn.
static func _sling(canvas: CanvasItem, origin: Vector2, direction: Vector2, reach: float,
		leaf_color: Color, bend: float) -> void:
	var cup_x := reach - 10.0
	var cup_y := snappedf(-bend * 14.0, PIXEL)
	var strap_end := cup_x - 8.0
	# Strap: two rows of 4 px blocks, sagging towards the cup more near the end.
	var strap: Array[Vector2] = []
	var x := 14.0
	while x <= strap_end:
		var t := (x - 14.0) / (strap_end - 14.0)
		var sag := -bend * 14.0 * t * t
		strap.append(Vector2(x, sag - 2.0).snapped(Vector2(PIXEL, PIXEL)))
		strap.append(Vector2(x, sag + 2.0).snapped(Vector2(PIXEL, PIXEL)))
		x += 4.0
	# Cup: a green half ring under the coconut.
	var cup: Array[Vector2] = []
	for j in range(5):
		var a := lerpf(0.0, PI, float(j) / 4.0)
		cup.append((Vector2(cup_x, cup_y) + Vector2.from_angle(a) * 12.0).snapped(Vector2(PIXEL, PIXEL)))
	canvas.draw_set_transform(origin, direction.angle())
	for at in strap:
		canvas.draw_rect(Rect2(at - Vector2.ONE * 2.0, Vector2.ONE * 4.0).grow(PIXEL), OUTLINE)
	for at in cup:
		canvas.draw_rect(Rect2(at - Vector2.ONE * 2.0, Vector2.ONE * 4.0).grow(PIXEL), OUTLINE)
	# The coconut sits in the cup, so it is drawn between the outline and the coloured blocks.
	canvas.draw_set_transform(origin + Vector2(cup_x, cup_y).rotated(direction.angle()), direction.angle())
	_coconut(canvas, 9.0, 1.0)
	canvas.draw_set_transform(origin, direction.angle())
	for i in range(strap.size()):
		var colour := PALM_A if posmod(i / 2 + i % 2, 2) == 0 else PALM_B
		canvas.draw_rect(Rect2(strap[i] - Vector2.ONE * 2.0, Vector2.ONE * 4.0), colour)
	for j in range(cup.size()):
		var cup_colour := PALM_A if j % 2 == 0 else PALM_B
		canvas.draw_rect(Rect2(cup[j] - Vector2.ONE * 2.0, Vector2.ONE * 4.0), cup_colour)
	_hand(canvas, leaf_color)
	canvas.draw_set_transform(Vector2.ZERO)


# A short wooden handle, a gold chain and a golden temple bell. bend and whip_tip swing the bell behind the turn.
static func _flail(canvas: CanvasItem, origin: Vector2, direction: Vector2, reach: float,
		leaf_color: Color, bend: float, whip_tip: float) -> void:
	var handle := Rect2(4.0, -3.0, 26.0, 6.0)
	var ring_a := Rect2(4.0, -5.0, 4.0, 10.0)
	var ring_b := Rect2(26.0, -5.0, 4.0, 10.0)
	var chain_start := 32.0
	var chain_end := reach - 24.0
	# The chain sways: the far links bend most, and the bell turns to follow the last segment.
	var sway := -bend * 10.0 - whip_tip * 14.0
	var links: Array[Vector2] = []
	for i in range(4):
		var x := chain_start + 6.0 * float(i)
		var t := (x - chain_start) / (chain_end - chain_start)
		links.append(Vector2(x, t * t * sway))
	var chain_tip := Vector2(chain_end, sway)
	var points := PackedVector2Array(links)
	points.append(chain_tip)
	var bell_angle := (chain_tip - links[3]).angle()
	var bell_centre := chain_tip + Vector2.from_angle(bell_angle) * 12.0
	canvas.draw_set_transform(origin, direction.angle())
	canvas.draw_rect(handle.grow(PIXEL), OUTLINE)
	canvas.draw_rect(ring_a.grow(PIXEL), OUTLINE)
	canvas.draw_rect(ring_b.grow(PIXEL), OUTLINE)
	canvas.draw_polyline(points, OUTLINE, PIXEL * 2.0)
	for link in links:
		canvas.draw_rect(Rect2(link.snapped(Vector2(PIXEL, PIXEL)) - Vector2.ONE * 2.0, Vector2.ONE * 4.0).grow(PIXEL), OUTLINE)
	canvas.draw_rect(handle, BROWN)
	canvas.draw_rect(Rect2(handle.position.x, handle.position.y, handle.size.x, 2.0), BROWN_LIGHT)
	canvas.draw_rect(Rect2(handle.position.x, 1.0, handle.size.x, 2.0), BROWN_DARK)
	canvas.draw_rect(ring_a, GOLD)
	canvas.draw_rect(ring_b, GOLD)
	for i in range(links.size()):
		var colour := GOLD if i % 2 == 0 else CHAIN_B
		canvas.draw_rect(Rect2(links[i].snapped(Vector2(PIXEL, PIXEL)) - Vector2.ONE * 2.0, Vector2.ONE * 4.0), colour)
	# The bell, in its own frame so it can turn to follow the chain.
	canvas.draw_set_transform(origin + bell_centre.rotated(direction.angle()), direction.angle() + bell_angle)
	_golden_bell(canvas)
	canvas.draw_set_transform(origin, direction.angle())
	_hand(canvas, leaf_color)
	canvas.draw_set_transform(Vector2.ZERO)


# A golden temple bell in its own frame: the narrow crown with its loop at -x, the flared rim at +x.
static func _golden_bell(canvas: CanvasItem) -> void:
	var crown := Rect2(-12.0, -3.0, 6.0, 6.0)
	var loop := Rect2(-16.0, -2.0, 4.0, 4.0)
	var clapper := Rect2(12.0, -2.0, 4.0, 4.0)
	canvas.draw_rect(clapper.grow(PIXEL), OUTLINE)
	canvas.draw_colored_polygon(_bell_points(PIXEL), OUTLINE)
	canvas.draw_rect(crown.grow(PIXEL), OUTLINE)
	canvas.draw_rect(loop.grow(PIXEL), OUTLINE)
	canvas.draw_colored_polygon(_bell_points(0.0), BELL_BASE)
	canvas.draw_rect(crown, BELL_BASE)
	canvas.draw_rect(loop, BELL_SHADE)
	canvas.draw_rect(Rect2(-4.0, -4.0, 12.0, 2.0), BELL_LIGHT)
	canvas.draw_rect(Rect2(-4.0, 4.0, 14.0, 2.0), BELL_SHADE)
	canvas.draw_rect(Rect2(6.0, -10.0, 4.0, 20.0), BELL_DARK)
	# A small fan-shaped ginkgo leaf in the middle of the bell.
	_sector(canvas, -1.2, 1.2, 0.0, 4.0, 1.0, BELL_MARK)
	canvas.draw_rect(clapper, CLAPPER)


# Bell outline with the shoulders straight and the rim flared. pad grows it on every side.
static func _bell_points(pad: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-6.0 - pad, -6.0 - pad), Vector2(-6.0 - pad, 6.0 + pad), Vector2(0.0, 9.0 + pad),
		Vector2(6.0, 11.0 + pad), Vector2(12.0 + pad, 12.0 + pad), Vector2(12.0 + pad, -12.0 - pad),
		Vector2(6.0, -11.0 - pad), Vector2(0.0, -9.0 - pad),
	])


# A brown coconut centred on the origin of the current transform: a dark shade, a lit upper-left,
# three dark eyes and pale fibre strokes, so it reads as a coconut at a glance.
static func _coconut(canvas: CanvasItem, radius: float, fade: float) -> void:
	canvas.draw_circle(Vector2.ZERO, radius + PIXEL, _fade(OUTLINE, fade))
	canvas.draw_circle(Vector2.ZERO, radius, _fade(COCO_SHADE, fade))
	canvas.draw_circle(Vector2(-radius * 0.08, -radius * 0.12), radius * 0.84, _fade(COCO_BASE, fade))
	canvas.draw_circle(Vector2(-radius * 0.35, -radius * 0.35), radius * 0.38, _fade(COCO_LIGHT, fade))
	for i in range(4):
		var a := -2.4 + float(i) * 0.55
		canvas.draw_line(Vector2.from_angle(a) * radius * 0.5, Vector2.from_angle(a + 0.25) * radius * 0.74,
				_fade(COCO_FIBRE, fade), PIXEL)
	var eyes: Array[Vector2] = [Vector2(-0.3, 0.05), Vector2(0.05, 0.3), Vector2(0.25, -0.1)]
	for eye in eyes:
		var at := (eye * radius).snapped(Vector2(PIXEL, PIXEL))
		canvas.draw_rect(Rect2(at, Vector2(PIXEL, PIXEL)), _fade(OUTLINE, fade))


# A thrown coconut, tumbling and hopping a little over its shadow.
static func _coconut_shot(canvas: CanvasItem, center: Vector2, age: float, radius: float, fade: float) -> void:
	canvas.draw_colored_polygon(_ellipse(center + Vector2(0.0, 8.0), radius, radius * 0.4, 12),
			_fade(OUTLINE, 0.3 * fade))
	var hop := absf(sin(age * 11.0)) * 8.0
	for side: float in [-1.0, 1.0]:
		var y := side * radius * 0.4 - hop
		canvas.draw_line(center + Vector2(-radius * 1.7, y), center + Vector2(-radius * 1.1, y),
				_fade(BIRCH, 0.5 * fade), PIXEL)
	canvas.draw_set_transform(center - Vector2(0.0, hop), age * 12.0)
	_coconut(canvas, radius * 0.8, fade)
	canvas.draw_set_transform(Vector2.ZERO)


# A rolled curl of birch bark on the ground. left runs 1 to 0 until it bursts. Under 0.4 it shakes and warms up.
static func bark_curl(canvas: CanvasItem, center: Vector2, left: float) -> void:
	var warm := clampf((0.4 - left) / 0.4, 0.0, 1.0)
	var shake := Vector2(sin(left * 90.0) * 2.0, 0.0) if left < 0.4 else Vector2.ZERO
	var body_colour := BIRCH.lerp(BARK_WARM, warm)
	var shade_colour := BIRCH_SHADE.lerp(BARK_WARM, warm * 0.5)
	canvas.draw_colored_polygon(_ellipse(center + Vector2(0.0, 12.0), 11.0, 3.5, 12), Color(OUTLINE, 0.3))
	canvas.draw_set_transform(center + shake, 0.0)
	var body := Rect2(-9.0, -8.0, 18.0, 18.0)
	canvas.draw_rect(body.grow(PIXEL), OUTLINE)
	canvas.draw_colored_polygon(_ellipse(Vector2(0.0, -8.0), 9.0 + PIXEL, 4.0 + PIXEL, 12), OUTLINE)
	canvas.draw_rect(body, body_colour)
	canvas.draw_rect(Rect2(5.0, -8.0, 4.0, 18.0), shade_colour)
	for dash in [Rect2(-6.0, -2.0, 4.0, 2.0), Rect2(1.0, 1.0, 4.0, 2.0), Rect2(-5.0, 4.0, 6.0, 2.0)]:
		canvas.draw_rect(dash, BARK_DASH)
	# The rolled top: a dark outer turn, a light middle turn and a peach core.
	canvas.draw_colored_polygon(_ellipse(Vector2(0.0, -8.0), 9.0, 4.0, 12), body_colour)
	canvas.draw_rect(Rect2(-5.0, -10.0, 10.0, 4.0), BARK_DASH)
	canvas.draw_rect(Rect2(-3.0, -9.0, 6.0, 2.0), body_colour)
	canvas.draw_rect(Rect2(-1.0, -9.0, 2.0, 2.0), PEACH)
	canvas.draw_set_transform(Vector2.ZERO)


# The curl bursts: a short flash, a pale ring and curled strips of white bark flying out to radius.
static func bark_burst(canvas: CanvasItem, center: Vector2, radius: float, progress: float) -> void:
	if progress >= 1.0:
		return
	var eased := 1.0 - pow(1.0 - progress, 3.0)
	var fade := 1.0 - progress
	if progress < 0.25:
		canvas.draw_circle(center, radius * 0.3, _fade(Color.WHITE, 1.0 - progress * 4.0))
	canvas.draw_arc(center, radius * eased, 0.0, TAU, 40, _fade(BIRCH, 0.8 * fade), PIXEL * 2.0)
	for i in range(14):
		var angle := float(i) * TAU / 14.0 + 0.2
		var dist := radius * (0.4 + 0.6 * fposmod(float(i) * 0.618, 1.0)) * eased
		var at := (center + Vector2.from_angle(angle) * dist).snapped(Vector2(PIXEL, PIXEL))
		canvas.draw_set_transform(at, progress * TAU * 1.5 + float(i) * 0.4)
		canvas.draw_rect(Rect2(-5.0, -2.0, 10.0, 4.0).grow(PIXEL), _fade(OUTLINE, fade))
		canvas.draw_rect(Rect2(-5.0, -2.0, 10.0, 2.0), _fade(BIRCH, fade))
		canvas.draw_rect(Rect2(-5.0, 0.0, 10.0, 2.0), _fade(PEACH, fade))
	canvas.draw_set_transform(Vector2.ZERO)


# A coconut on its way down. A shadow grows on the ground and a dashed ring marks where it hits.
static func falling_coconut(canvas: CanvasItem, center: Vector2, radius: float, progress: float) -> void:
	if progress >= 1.0:
		return
	var fall := progress * progress
	var shadow_size := 12.0 * lerpf(0.3, 1.0, progress)
	canvas.draw_colored_polygon(_ellipse(center, shadow_size, shadow_size * 0.5, 12),
			Color(OUTLINE, lerpf(0.15, 0.4, progress)))
	for i in range(16):
		var a := float(i) * TAU / 16.0
		canvas.draw_arc(center, radius, a, a + TAU / 32.0, 3, Color(Color.WHITE, 0.25), PIXEL)
	canvas.draw_set_transform(center - Vector2(0.0, 110.0 * (1.0 - fall)), progress * 3.0)
	_coconut(canvas, 9.0, 1.0)
	canvas.draw_set_transform(Vector2.ZERO)


# The coconut lands and splits: a pale ring as wide as the hit, two shell halves that hop apart,
# and drops of milk that fly out.
static func coconut_land(canvas: CanvasItem, center: Vector2, radius: float, progress: float) -> void:
	if progress >= 1.0:
		return
	var eased := 1.0 - pow(1.0 - progress, 3.0)
	var fade := 1.0 - progress
	var hop := sin(progress * PI) * radius * 0.3
	canvas.draw_arc(center, radius * eased, 0.0, TAU, 40, _fade(MILK, 0.8 * fade), PIXEL * 2.0)
	# Shell halves: brown outside, milk-white inside, one to each side.
	for side: float in [-1.0, 1.0]:
		var at := center + Vector2(side * radius * 0.6 * eased, -hop)
		var turn := (0.0 if side > 0.0 else PI) + side * progress * 2.0
		canvas.draw_set_transform(at.snapped(Vector2(PIXEL, PIXEL)), turn)
		_sector(canvas, -PI * 0.5, PI * 0.5, 0.0, 13.0, 0.0, _fade(OUTLINE, fade))
		_sector(canvas, -PI * 0.5, PI * 0.5, 0.0, 11.0, 0.0, _fade(BROWN, fade))
		_sector(canvas, -PI * 0.5, PI * 0.5, 0.0, 7.0, 0.0, _fade(MILK, fade))
	canvas.draw_set_transform(Vector2.ZERO)
	# Ten milk drops, flying out to half to full radius.
	for i in range(10):
		var angle := float(i) * TAU / 10.0 + 0.5
		var dist := radius * lerpf(0.5, 1.0, fposmod(float(i) * 0.618, 1.0)) * eased
		var at := (center + Vector2.from_angle(angle) * dist - Vector2(0.0, hop * 0.5)).snapped(Vector2(PIXEL, PIXEL))
		var drop := Rect2(at - Vector2.ONE * 2.0, Vector2.ONE * 4.0)
		canvas.draw_rect(drop.grow(PIXEL), _fade(OUTLINE, fade))
		canvas.draw_rect(drop, _fade(MILK, fade))


# A bell rings: three golden rings run out to radius one behind the other, carrying ginkgo leaves.
static func toll(canvas: CanvasItem, center: Vector2, radius: float, progress: float) -> void:
	if progress >= 1.0:
		return
	var fade := 1.0 - progress
	var thin := 0.5 + 0.5 * fade
	# Each ring starts 0.15 of progress after the one in front, so the first reaches radius at the end.
	for i in range(3):
		var p := clampf(progress - 0.15 * float(i), 0.0, 1.0)
		if p <= 0.0:
			continue
		var ring := radius * (1.0 - pow(1.0 - p, 3.0))
		canvas.draw_arc(center, ring, 0.0, TAU, 48, _fade(OUTLINE, 0.6 * fade), 6.0 * thin)
		canvas.draw_arc(center, ring, 0.0, TAU, 48, _fade(GOLD, fade), 3.0 * thin)
	# Twelve small fan-shaped ginkgo leaves carried outwards and turning.
	var eased := 1.0 - pow(1.0 - progress, 3.0)
	for i in range(12):
		var angle := float(i) * TAU / 12.0 + 0.25
		var dist := radius * (0.35 + 0.6 * fposmod(float(i) * 0.618, 1.0)) * eased
		var at := (center + Vector2.from_angle(angle) * dist).snapped(Vector2(PIXEL, PIXEL))
		var colour := LEAF_GOLD if i % 2 == 0 else LEAF_GOLD_LIGHT
		canvas.draw_set_transform(at, progress * 6.0 + float(i))
		_sector(canvas, -1.1, 1.1, 0.0, 6.0, 1.0, _fade(OUTLINE, fade))
		_sector(canvas, -1.1, 1.1, 0.0, 4.0, 1.0, _fade(colour, fade))
	canvas.draw_set_transform(Vector2.ZERO)


# Quick Cuts: one small white mark over the leaf for every hit in a row, and a dark one for each still missing.
static func streak(canvas: CanvasItem, center: Vector2, count: int, most: int) -> void:
	for i in range(most):
		var angle := -PI * 0.5 + (float(i) - (most - 1) * 0.5) * 0.3
		var mark := Rect2((center + Vector2.from_angle(angle) * 36.0).snapped(Vector2(PIXEL, PIXEL)) - Vector2(2.0, 3.0), Vector2(4.0, 6.0))
		canvas.draw_rect(mark.grow(PIXEL), _fade(OUTLINE, 1.0 if i < count else 0.35))
		if i < count:
			canvas.draw_rect(mark, BIRCH if count < most else GOLD)
