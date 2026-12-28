extends RefCounted

# Petals (blossom) or narrow leaves (weeping willow) that drift down out of the crown and lie on the ground.
# Each one's place depends only on its index and the time, so the drawing is the same every run
# and nothing is random between frames.

const RootArt := preload("res://scripts/root_art.gd")
# Share of each fall spent in the air; the rest of the cycle the petal lies still on the ground.
const FALL_END := 0.85
# Share of each fall spent fading in from nothing.
const FADE_IN := 0.1

# Small notched petal, about 5 px across, drawn in its own space before it turns and tilts.
const BLOSSOM_SHAPE := [
	Vector2(-2.5, -0.5), Vector2(-1.2, -2.2), Vector2(0.0, -1.0),
	Vector2(1.2, -2.2), Vector2(2.5, -0.5), Vector2(0.0, 2.2),
]
# Narrow leaf, 8 px long and 2.5 px across.
const LEAF_SHAPE := [Vector2(-4.0, 0.0), Vector2(0.0, -1.25), Vector2(4.0, 0.0), Vector2(0.0, 1.25)]
# Five-pointed maple leaf, about 8 px across: a tall top point, two side points, two low points.
const MAPLE_SHAPE := [
	Vector2(0.0, -4.0), Vector2(1.0, -1.8), Vector2(4.0, -2.6), Vector2(2.1, -0.3), Vector2(3.4, 2.0),
	Vector2(0.6, 1.0), Vector2(-0.6, 1.0), Vector2(-3.4, 2.0), Vector2(-2.1, -0.3), Vector2(-4.0, -2.6),
	Vector2(-1.0, -1.8),
]
# Pine needle, 8 px long and 1.4 px wide.
const NEEDLE_SHAPE := [Vector2(-4.0, -0.7), Vector2(4.0, 0.0), Vector2(-4.0, 0.7)]
# Small ginkgo fan, about 8 px across: a narrow stem at the bottom, a wide wavy top and a notch in the middle.
const FAN_SHAPE := [
	Vector2(0.0, 3.5), Vector2(-0.8, 1.8), Vector2(-3.2, 0.2), Vector2(-4.0, -1.6),
	Vector2(-2.8, -2.6), Vector2(-1.8, -2.0), Vector2(-0.8, -3.0), Vector2(0.0, -1.6),
	Vector2(0.8, -3.0), Vector2(1.8, -2.0), Vector2(2.8, -2.6), Vector2(4.0, -1.6),
	Vector2(3.2, 0.2), Vector2(0.8, 1.8),
]
# Small pointed oval leaf, 6 px long and 4 px wide.
const OVAL_SHAPE := [
	Vector2(-3.0, 0.0), Vector2(-1.0, -2.0), Vector2(1.0, -2.0),
	Vector2(3.0, 0.0), Vector2(1.0, 2.0), Vector2(-1.0, 2.0),
]


# Draws every falling part for the tree in look. area is the crown in map coordinates;
# offset is added to every position. ground_y maps an x to the ground's y at that x.
static func draw(canvas: CanvasItem, offset: Vector2, area: Rect2, ground_y: Callable, look: Dictionary, time: float) -> void:
	var count := int(look["falling"])
	var foliage: String = look["foliage"]
	var shape: Array = LEAF_SHAPE
	if foliage == "blossom":
		shape = BLOSSOM_SHAPE
	elif foliage == "leaves":
		shape = MAPLE_SHAPE
	elif foliage == "needles":
		shape = NEEDLE_SHAPE
	elif foliage == "fans":
		shape = FAN_SHAPE
	# An oval falling shape wins over the foliage kind.
	if look.get("falling_shape", "") == "oval":
		shape = OVAL_SHAPE
	var leaf_mid: Color = look["leaf_mid"]
	var leaf_young: Color = look["leaf_young"]
	for index in range(count):
		var seed_value := index + 1000
		var start_x := area.position.x + _unit(seed_value, 1) * area.size.x
		# Start somewhere in the upper two thirds of the crown.
		var start_y := area.position.y + _unit(seed_value, 4) * area.size.y * 2.0 / 3.0
		var fall_time := lerpf(6.0, 11.0, _unit(seed_value, 2))
		var phase := _unit(seed_value, 3)
		var cycle := fposmod(time / fall_time + phase, 1.0)
		var fall := clampf(cycle / FALL_END, 0.0, 1.0)
		# The wind carries it right; the sway fades out as it lands so it lies still.
		var drift := lerpf(30.0, 90.0, _unit(seed_value, 5))
		var sway_speed := lerpf(0.9, 1.5, _unit(seed_value, 6))
		var sway := sin(time * sway_speed + _unit(seed_value, 7) * TAU) * 5.0 * (1.0 - fall)
		var x := start_x + drift * fall + sway
		var ground: float = ground_y.call(x)
		var y := lerpf(start_y, ground, fall)
		var alpha := smoothstep(0.0, FADE_IN, cycle) * (1.0 - smoothstep(FALL_END, 1.0, cycle))
		if alpha <= 0.0:
			continue
		# Turning shows as the petal's width changing with a cosine; it never goes fully edge-on.
		var turn_speed := lerpf(1.6, 2.6, _unit(seed_value, 8))
		var width_scale := 0.2 + 0.8 * absf(cos(time * turn_speed + phase * TAU))
		var tilt := sin(time * 1.1 + _unit(seed_value, 9) * TAU) * 0.5 * (1.0 - fall)
		var colour := leaf_mid.lerp(leaf_young, _unit(seed_value, 10))
		var at := offset + Vector2(x, y)
		var points := PackedVector2Array()
		for point: Vector2 in shape:
			points.append(at + (point * Vector2(width_scale, 1.0)).rotated(tilt))
		canvas.draw_colored_polygon(points, Color(colour, alpha))


# A seeded value from 0 to 1.
static func _unit(seed_value: int, index: int) -> float:
	return RootArt.noise(seed_value, index) * 0.5 + 0.5
