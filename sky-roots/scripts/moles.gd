extends RefCounted

# A mole burrow at the far right of the map. burrow() draws the cut-away hill, tunnels and
# rooms once; update() advances one clock; draw() puts every mole where that clock says.
# Each route is a list of timed legs, so any moment can be worked out from the clock alone.

const RootArt := preload("res://scripts/root_art.gd")
const PixelArt := preload("res://scripts/pixel_art.gd")

const AREA := Rect2(2030.0, 230.0, 360.0, 230.0)
# The dug-out part underground, which rocks and loam keep clear of.
const BURROW := Rect2(2036.0, 300.0, 334.0, 148.0)
const MAX_DELTA := 0.1
const LOOP := 32.0
const DIG_LOOP := 7.0
const CELL := 2.0
const OUTLINE := 2.0

const BIG_X := 2140.0
const SMALL_X := 2310.0
const NEST_X := 2092.0
const LARDER_X := 2322.0
const DIG_X := 2215.0
const BABY_X := 2068.0
const GRASS_LEFT := 2072.0
const GRASS_RIGHT := 2364.0
const BEETLE_X := 2376.0
# Corridor centre line sits at 400, so its floor is at 412 and a mole's feet at 411.
const TUNNEL_Y := 400.0
const FLOOR_FEET := 411.0
const DIG_FEET := 435.0
const BABY_FEET := 406.0
const SHAFT_INSET := 11.0

const BURROW_EDGE := Color("#160e09")
const HOLE := Color("#4a3322")
const HOLE_FLOOR := Color("#5f4330")
const HOLE_RIM := Color("#7d5c3e")
const MOUND := Color("#4a3322")
const MOUND_RIM := Color("#6e5038")
const MOUND_CRUMB := Color("#7a5b40")
const OPENING := Color("#0f0905")
const STRAW := Color("#b8964f")
const STRAW_LIGHT := Color("#dcc07a")
const SEED := Color("#c9a060")
const ROOT := Color("#4e3520")
const ROOT_LIGHT := Color("#8c6239")
const PEBBLE := Color("#6b6258")
const PEBBLE_LIGHT := Color("#a09688")
const CAP := Color("#8fdcc0")
const CAP_DARK := Color("#3f8c7a")
const STEM := Color("#e6dcc4")
const GLOW := Color(0.56, 0.9, 0.76, 0.12)
const GLOW_STRONG := Color(0.56, 0.9, 0.76, 0.2)
const WORM := Color("#c9707a")
const WORM_DARK := Color("#6e3340")
const CRUMB := Color("#8a6240")
const CLOD := Color("#6b4a30")
const MOLE_BLUE := Color("#5d6b7d")
const MOLE_BROWN := Color("#7a6250")
const PINK := Color("#e7939f")
const PINK_DARK := Color("#b0606e")
const NOSE := Color("#f2aab6")
const EYE := Color("#120a07")

const BEETLE_PALETTE := {
	"b": Color("#1e1630"),
	"G": Color("#4b3a6b"),
	"g": Color("#8b78b4"),
}

# Mole sprites face right and are 14x9 cells; the baby is 8x6 cells.
const WALK_A := [
	"....bbbbbb....",
	"...bBBBBBBBb..",
	"..bBBBBBBBBKb.",
	".bBBBBBBBBBBBN",
	"bBBBBBBBBBBBBb",
	"bBLLLLLLLLBBPP",
	"bBLLLLLLLLLBPP",
	".bbLLLLLLLbb..",
	"..pp.pp...pp..",
]
const WALK_B := [
	"....bbbbbb....",
	"...bBBBBBBBb..",
	"..bBBBBBBBBKb.",
	".bBBBBBBBBBBBN",
	"bBBBBBBBBBBBBb",
	"bBLLLLLLLLBBPP",
	"bBLLLLLLLLLBPP",
	".bbLLLLLLLbb..",
	"..pp...pp..pp.",
]
const CLIMB_A := [
	"...bbbbbbbb...",
	"..bBBBBBBBBBBb",
	"PPbBBBBBBBBbPP",
	"PPbBKBBBBKBbPP",
	".bBBBBBNBBBBb.",
	"..bLLLLLLLLbb.",
	".bbLLLLLLLLbb.",
	"..bbbbbbbbbb..",
	"..pp......pp..",
]
const CLIMB_B := [
	"...bbbbbbbb...",
	"..bBBBBBBBBBBb",
	"PPbBBBBBBBBbPP",
	"PPbBKBBBBKBbPP",
	".bBBBBBNBBBBb.",
	"..bLLLLLLLLbb.",
	".bbLLLLLLLLbb.",
	"..bbbbbbbbbb..",
	"..pp.....pp...",
]
const PEEK_L := [
	"....bbbbbb....",
	"...bBBBBBBBb..",
	"..bBKBBBBBBBb.",
	".bBBBBBBBBBBb.",
	"PPbLLLLLLLLbPP",
	"..bLLLLLLLLbb.",
	"..bbbbbbbbbb..",
	"..............",
	"..............",
]
const PEEK_R := [
	"....bbbbbb....",
	"...bBBBBBBBb..",
	"..bBBBBBBKBBb.",
	".bBBBBBBBBBBb.",
	"PPbLLLLLLLLbPP",
	"..bLLLLLLLLbb.",
	"..bbbbbbbbbb..",
	"..............",
	"..............",
]
const SNIFF := [
	"....bbbbbb....",
	"...bBBBBBBBb..",
	"..bBBBBBBBBKb.",
	"..bBBBBBBBBBBb",
	"bBBBBBBBBBBBBN",
	"bBLLLLLLLLBBPP",
	"bBLLLLLLLLLBPP",
	".bbLLLLLLLbb..",
	"..pp.pp...pp..",
]
const EAT_B := [
	"....bbbbbb....",
	"...bBBBBBBBb..",
	"..bBBBBBBBBKb.",
	"..bBBBBBBBBBBb",
	"bBBBBBBBBBBKKN",
	"bBLLLLLLLLBBPP",
	"bBLLLLLLLLLBPP",
	".bbLLLLLLLbb..",
	"..pp.pp...pp..",
]
const DIG_A := [
	"....bbbbbb....",
	"...bBBBBBBBb..",
	"..bBBBBBBBBKb.",
	".bBBBBBBBBBBPP",
	"bBBBBBBBBBBBPP",
	"bBLLLLLLLLBBBB",
	"bBLLLLLLLLLBBB",
	".bbLLLLLLLbb..",
	"..pp.pp...pp..",
]
const DIG_B := [
	"....bbbbbb....",
	"...bBBBBBBBb..",
	"..bBBBBBBBBKb.",
	".bBBBBBBBBBBBB",
	"bBBBBBBBBBBBBb",
	"bBLLLLLLLLBBPP",
	"bBLLLLLLLLLBPP",
	".bbLLLLLLLbb..",
	"..pp.pp...pp..",
]
const BABY_SLEEP_A := [
	"..bbbbb.",
	".bBBBBBb",
	"bBKKBBBB",
	"bBLLLLBN",
	"bLLLLLLb",
	"pp....pp",
]
const BABY_SLEEP_B := [
	"..bbbbb.",
	".bBBBBBb",
	"bBKKBBBB",
	"bBLLLLLN",
	"bBLLLLBb",
	"pp....pp",
]
const BABY_WAKE := [
	"..bbbbb.",
	".bBBBBBb",
	"bBKBBKBB",
	"bBBBBBBN",
	"PBLLLLBP",
	".pp..pp.",
]
const BEETLE := [
	"..bbbb..",
	".bGGGGb.",
	"bGgGGgGb",
	"bGGbbGGb",
	".bbbbbb.",
]

var _t := 0.0
var _sprites := {}
var _forager_a: Array = []
var _forager_b: Array = []


func _init() -> void:
	var mole_maker := func(colour: Color) -> Dictionary: return _mole_palette(colour)
	var beetle_maker := func(_colour: Color) -> Dictionary: return BEETLE_PALETTE
	var sniff: PixelArt.Sprite = PixelArt.Sprite.new(_rows(SNIFF), mole_maker)
	_sprites = {
		"walk_a": PixelArt.Sprite.new(_rows(WALK_A), mole_maker),
		"walk_b": PixelArt.Sprite.new(_rows(WALK_B), mole_maker),
		"climb_a": PixelArt.Sprite.new(_rows(CLIMB_A), mole_maker),
		"climb_b": PixelArt.Sprite.new(_rows(CLIMB_B), mole_maker),
		"peek_l": PixelArt.Sprite.new(_rows(PEEK_L), mole_maker),
		"peek_r": PixelArt.Sprite.new(_rows(PEEK_R), mole_maker),
		"sniff": sniff,
		"eat_a": sniff,
		"eat_b": PixelArt.Sprite.new(_rows(EAT_B), mole_maker),
		"dig_a": PixelArt.Sprite.new(_rows(DIG_A), mole_maker),
		"dig_b": PixelArt.Sprite.new(_rows(DIG_B), mole_maker),
		"sleep_a": PixelArt.Sprite.new(_rows(BABY_SLEEP_A), mole_maker),
		"sleep_b": PixelArt.Sprite.new(_rows(BABY_SLEEP_B), mole_maker),
		"wake": PixelArt.Sprite.new(_rows(BABY_WAKE), mole_maker),
		"beetle": PixelArt.Sprite.new(_rows(BEETLE), beetle_maker),
	}
	_forager_a = [
		_leg(0.0, 4.0, [_f(NEST_X, FLOOR_FEET)], "waiting", ["walk_a"], 0.0, false),
		_leg(4.0, 7.0, [_f(NEST_X, FLOOR_FEET), _f(BIG_X, FLOOR_FEET)], "walking", ["walk_a", "walk_b"], 4.0, false),
		_leg(7.0, 11.0, [_f(BIG_X, FLOOR_FEET), _g(BIG_X, -8.0)], "walking", ["climb_a", "climb_b"], 3.0, false),
		_leg(11.0, 12.2, [_g(BIG_X, -8.0)], "looking", ["peek_l"], 0.0, false),
		_leg(12.2, 13.5, [_g(BIG_X, -8.0)], "looking", ["peek_r"], 0.0, false),
		_leg(13.5, 14.0, [_g(BIG_X, -8.0), _g(BIG_X, 1.0)], "walking", ["walk_a"], 0.0, true),
		_leg(14.0, 17.0, [_g(BIG_X, 1.0), _g(GRASS_LEFT, 1.0)], "walking", ["walk_a", "walk_b"], 4.0, true),
		_leg(17.0, 18.5, [_g(GRASS_LEFT, 1.0)], "foraging", ["sniff"], 0.0, true),
		_leg(18.5, 19.5, [_g(GRASS_LEFT, 1.0)], "foraging", ["sniff"], 0.0, true),
		_leg(19.5, 23.0, [_g(GRASS_LEFT, 1.0)], "eating", ["eat_a", "eat_b"], 3.0, true),
		_leg(23.0, 25.5, [_g(GRASS_LEFT, 1.0), _g(BIG_X, -8.0)], "walking", ["walk_a", "walk_b"], 4.0, false),
		_leg(25.5, 29.0, [_g(BIG_X, -8.0), _f(BIG_X, FLOOR_FEET)], "walking", ["climb_a", "climb_b"], 3.0, false),
		_leg(29.0, 31.0, [_f(BIG_X, FLOOR_FEET), _f(NEST_X, FLOOR_FEET)], "walking", ["walk_a", "walk_b"], 4.0, true),
		_leg(31.0, 32.0, [_f(NEST_X, FLOOR_FEET)], "waiting", ["walk_a"], 0.0, false),
	]
	_forager_b = [
		_leg(0.0, 4.0, [_f(LARDER_X, FLOOR_FEET)], "waiting", ["walk_a"], 0.0, true),
		_leg(4.0, 5.5, [_f(LARDER_X, FLOOR_FEET), _f(SMALL_X, FLOOR_FEET)], "walking", ["walk_a", "walk_b"], 4.0, true),
		_leg(5.5, 9.5, [_f(SMALL_X, FLOOR_FEET), _g(SMALL_X, -6.0)], "walking", ["climb_a", "climb_b"], 3.0, false),
		_leg(9.5, 10.7, [_g(SMALL_X, -6.0)], "looking", ["peek_l"], 0.0, false),
		_leg(10.7, 12.0, [_g(SMALL_X, -6.0)], "looking", ["peek_r"], 0.0, false),
		_leg(12.0, 12.5, [_g(SMALL_X, -6.0), _g(SMALL_X, 1.0)], "walking", ["walk_a"], 0.0, false),
		_leg(12.5, 15.0, [_g(SMALL_X, 1.0), _g(GRASS_RIGHT, 1.0)], "walking", ["walk_a", "walk_b"], 4.0, false),
		_leg(15.0, 17.5, [_g(GRASS_RIGHT, 1.0)], "foraging", ["sniff"], 0.0, false),
		_leg(17.5, 20.0, [_g(GRASS_RIGHT, 1.0), _g(SMALL_X, 1.0)], "walking", ["walk_a", "walk_b"], 4.0, true),
		_leg(20.0, 20.5, [_g(SMALL_X, 1.0), _g(SMALL_X, -6.0)], "walking", ["walk_a"], 0.0, true),
		_leg(20.5, 24.0, [_g(SMALL_X, -6.0), _f(SMALL_X, FLOOR_FEET)], "walking", ["climb_a", "climb_b"], 3.0, true),
		_leg(24.0, 25.0, [_f(SMALL_X, FLOOR_FEET), _f(LARDER_X, FLOOR_FEET)], "walking", ["walk_a", "walk_b"], 4.0, false),
		_leg(25.0, 32.0, [_f(LARDER_X, FLOOR_FEET)], "waiting", ["walk_a"], 0.0, true),
	]


# What the two foragers, the digger and the baby are doing, in that order.
func states() -> Array[String]:
	var phase := fposmod(_t, LOOP)
	return [
		_leg_at(_forager_a, phase)["state"], _leg_at(_forager_b, fposmod(_t + LOOP * 0.5, LOOP))["state"],
		"digging" if _is_scraping(fposmod(_t, DIG_LOOP)) else "waiting",
		"waiting" if _baby_is_awake(phase) else "sleeping",
	]


func update(delta: float) -> void:
	_t += clampf(delta, 0.0, MAX_DELTA)


func draw(canvas: CanvasItem, offset: Vector2, surface: Callable) -> void:
	var phase_a := fposmod(_t, LOOP)
	var phase_b := fposmod(_t + LOOP * 0.5, LOOP)
	var dig := fposmod(_t, DIG_LOOP)
	var pose_a := _pose(_forager_a, phase_a, surface)
	var pose_b := _pose(_forager_b, phase_b, surface)
	_draw_baby(canvas, offset, phase_a)
	_draw_digger(canvas, offset, dig)
	_sprite(canvas, offset, pose_b["frame"], MOLE_BROWN, pose_b["feet"], pose_b["left"], 10.0)
	_sprite(canvas, offset, pose_a["frame"], MOLE_BLUE, pose_a["feet"], pose_a["left"], 10.0)
	_draw_beetles(canvas, offset, phase_b, pose_b, surface)
	_draw_worm(canvas, offset, phase_a, pose_a, surface)
	_draw_crumbs(canvas, offset, phase_a, pose_a)


# Draws the parts that never move. Called rarely, so it may build a fair amount of shape.
static func burrow(canvas: CanvasItem, offset: Vector2, surface: Callable) -> void:
	_mound(canvas, offset, surface, BIG_X, 36.0, 19.0, 11)
	_mound(canvas, offset, surface, SMALL_X, 27.0, 14.0, 12)
	# Every room and tunnel is drawn once per layer, so together they read as one hollow.
	_hollow(canvas, offset, surface, 5.5, BURROW_EDGE)
	_hollow(canvas, offset, surface, 3.0, HOLE_RIM)
	_hollow(canvas, offset, surface, 0.0, HOLE)
	_claw_marks(canvas, offset)
	_floor(canvas, offset)
	_opening(canvas, offset, BIG_X, surface)
	_opening(canvas, offset, SMALL_X, surface)
	_bed(canvas, offset)
	_larder_pile(canvas, offset)
	for root: Vector3 in [Vector3(2074.0, 372.0, 15.0), Vector3(2172.0, 385.0, 13.0), Vector3(2244.0, 385.0, 11.0), Vector3(2266.0, 386.0, 9.0), Vector3(2336.0, 374.0, 13.0)]:
		_root(canvas, offset, _wind(Vector2(root.x, root.y)), root.z, int(root.x))
	for pebble: Vector3 in [Vector3(2108.0, 377.0, 3.2), Vector3(2160.0, 416.0, 3.4), Vector3(2256.0, 415.0, 2.8), Vector3(2305.0, 377.0, 3.0), Vector3(2130.0, 350.0, 2.6), Vector3(2186.0, 433.0, 3.4)]:
		_pebble(canvas, offset, _wind(Vector2(pebble.x, pebble.y)), pebble.z, int(pebble.x))
	_mushroom(canvas, offset, _wind(Vector2(2121.0, FLOOR_FEET)), 121)
	_mushroom(canvas, offset, _wind(Vector2(2352.0, FLOOR_FEET)), 127)


# The whole burrow in one colour, a little larger for each value of grow.
static func _hollow(canvas: CanvasItem, offset: Vector2, surface: Callable, grow: float, colour: Color) -> void:
	var corridor := PackedVector2Array()
	for step in range(23):
		corridor.append(_wind(Vector2(lerpf(NEST_X, LARDER_X, step / 22.0), TUNNEL_Y)))
	_passage(canvas, offset, corridor, 12.5 + grow, colour, 31)
	for shaft: float in [BIG_X, SMALL_X]:
		var top := float(surface.call(shaft)) - SHAFT_INSET
		var line := PackedVector2Array()
		for step in range(13):
			line.append(_wind(Vector2(shaft, lerpf(top, TUNNEL_Y, step / 12.0))))
		_passage(canvas, offset, line, 12.0 + grow, colour, int(shaft))
	_chamber(canvas, offset, Vector2(2086.0, 394.0), Vector2(46.0, 25.0), grow, FLOOR_FEET + 1.0, colour, 51)
	_chamber(canvas, offset, Vector2(2326.0, 395.0), Vector2(39.0, 23.0), grow, FLOOR_FEET + 1.0, colour, 57)
	_chamber(canvas, offset, Vector2(2211.0, 420.0), Vector2(31.0, 22.0), grow, DIG_FEET + 1.0, colour, 63)


# A round-ended tunnel whose walls bulge and narrow a little along the way.
static func _passage(canvas: CanvasItem, offset: Vector2, path: PackedVector2Array, half: float, colour: Color, seed_value: int) -> void:
	var widths := PackedFloat32Array()
	for index in range(path.size()):
		widths.append((half + 1.8 * RootArt.noise(seed_value, index)) * 2.0)
	RootArt.ribbon(canvas, _moved(path, offset), widths, colour, colour)


# A dug-out room: a lumpy dome over a flat floor.
static func _chamber(
	canvas: CanvasItem, offset: Vector2, centre: Vector2, radius: Vector2, grow: float,
	floor_y: float, colour: Color, seed_value: int
) -> void:
	var outline := PackedVector2Array()
	for step in range(26):
		var angle := TAU * step / 26.0
		var bulge := 1.0 + 0.07 * RootArt.noise(seed_value, step)
		var point := centre + Vector2(cos(angle) * (radius.x * bulge + grow), sin(angle) * (radius.y * bulge + grow))
		point.y = minf(point.y, floor_y + grow)
		outline.append(_wind(point))
	_fill(canvas, offset, outline, colour)


# Trodden earth along the bottom, lighter where paws have packed it down.
static func _floor(canvas: CanvasItem, offset: Vector2) -> void:
	for stretch: Vector3 in [Vector3(2046.0, 2196.0, FLOOR_FEET), Vector3(2234.0, 2360.0, FLOOR_FEET), Vector3(2187.0, 2235.0, DIG_FEET)]:
		var path := PackedVector2Array()
		var widths := PackedFloat32Array()
		for step in range(16):
			var along := step / 15.0
			path.append(_wind(Vector2(lerpf(stretch.x, stretch.y, along), stretch.z - 0.5)) + offset)
			widths.append(1.0 + (3.6 + RootArt.noise(int(stretch.x), step)) * sqrt(sin(PI * along)))
		RootArt.ribbon(canvas, path, widths, HOLE_FLOOR, HOLE_FLOOR.lightened(0.08))


# Short scrapes on the back wall, where the moles dug.
static func _claw_marks(canvas: CanvasItem, offset: Vector2) -> void:
	for index in range(26):
		var x := lerpf(2056.0, 2352.0, (index + 0.5) / 26.0) + 4.0 * RootArt.noise(83, index)
		var at := _wind(Vector2(x, 396.0 + 6.0 * RootArt.noise(89, index)))
		var tone := HOLE.darkened(0.22) if index % 3 != 0 else HOLE_FLOOR
		for claw in range(3):
			var start := at + Vector2(claw * 2.6, claw * 0.8)
			canvas.draw_line(start + offset, start + offset + Vector2(-1.8, 4.6), tone, 1.0)


static func _rows(source: Array) -> Array[String]:
	var rows: Array[String] = []
	for row in source:
		rows.append(row)
	return rows


static func _mole_palette(colour: Color) -> Dictionary:
	return {
		"B": colour,
		"b": colour.darkened(0.3),
		"L": colour.lightened(0.35),
		"P": PINK,
		"p": PINK_DARK,
		"N": NOSE,
		"K": EYE,
	}


static func _f(x: float, y: float) -> Vector3:
	return Vector3(x, y, 0.0)


# Grass point: y is an offset from the surface line (feet sit at surface + 1 + offset).
static func _g(x: float, dy: float) -> Vector3:
	return Vector3(x, dy, 1.0)


static func _leg(t0: float, t1: float, points: Array, state: String, frames: Array, fps: float, left: bool) -> Dictionary:
	return {"t0": t0, "t1": t1, "pts": points, "state": state, "frames": frames, "fps": fps, "left": left}


static func _resolve(point: Vector3, surface: Callable) -> Vector2:
	if point.z > 0.5:
		var x := point.x
		return Vector2(x, float(surface.call(x)) + 1.0 + point.y)
	return Vector2(point.x, point.y)


# Feet position for a moment inside a leg. Grass legs follow the surface at each x.
static func _feet(leg: Dictionary, phase: float, surface: Callable) -> Vector2:
	var points: Array = leg["pts"]
	if points.size() == 1:
		return _resolve(points[0], surface)
	var lengths := PackedFloat32Array()
	var total := 0.0
	for k in range(points.size() - 1):
		var step := _resolve(points[k + 1], surface).distance_to(_resolve(points[k], surface))
		lengths.append(step)
		total += step
	var span := float(leg["t1"]) - float(leg["t0"])
	var along := clampf((phase - float(leg["t0"])) / span, 0.0, 1.0) * total
	var index := 0
	while index < lengths.size() - 1 and along > lengths[index]:
		along -= lengths[index]
		index += 1
	var u := 0.0
	if lengths[index] > 0.0:
		u = clampf(along / lengths[index], 0.0, 1.0)
	var a: Vector3 = points[index]
	var b: Vector3 = points[index + 1]
	var x := lerpf(a.x, b.x, u)
	var y := lerpf(_resolve(a, surface).y, _resolve(b, surface).y, u)
	if a.z > 0.5 and b.z > 0.5:
		y = float(surface.call(x)) + 1.0 + lerpf(a.y, b.y, u)
	return Vector2(x, y)


static func _leg_at(route: Array, phase: float) -> Dictionary:
	for leg: Dictionary in route:
		if phase >= float(leg["t0"]) and phase < float(leg["t1"]):
			return leg
	return route[route.size() - 1]


static func _pose(route: Array, phase: float, surface: Callable) -> Dictionary:
	var leg := _leg_at(route, phase)
	var frames: Array = leg["frames"]
	var index := 0
	if frames.size() > 1:
		index = int((phase - float(leg["t0"])) * float(leg["fps"])) % frames.size()
	return {"feet": _wind(_feet(leg, phase, surface)), "frame": frames[index], "left": leg["left"]}


# The routes are planned as straight lines. This bends them, and the tunnels around them,
# into a winding burrow. It changes nothing at the surface.
static func _wind(point: Vector2) -> Vector2:
	var deep := clampf((point.y - 330.0) / 50.0, 0.0, 1.0)
	var in_shaft := clampf((point.y - 300.0) / 20.0, 0.0, 1.0) * clampf((400.0 - point.y) / 30.0, 0.0, 1.0)
	return point + Vector2(
		7.0 * sin((point.y - 300.0) * 0.05 + point.x) * in_shaft,
		7.0 * sin((point.x - 2060.0) * 0.031) * deep
	)


static func _is_scraping(dig: float) -> bool:
	return dig < 2.2 or (dig >= 3.6 and dig < 5.8)


# Awake while the first forager is in the nest room.
static func _baby_is_awake(phase: float) -> bool:
	return phase >= 31.0 or phase < 4.0


# Where the nose of a mole sits, for things carried or eaten.
static func _mouth(pose: Dictionary) -> Vector2:
	var feet: Vector2 = pose["feet"]
	var centre := feet - Vector2(0.0, 10.0)
	var reach := -12.0 if pose["left"] else 12.0
	return centre + Vector2(reach, -11.0)


func _sprite(canvas: CanvasItem, offset: Vector2, key: String, colour: Color, feet: Vector2, left: bool, half_height: float) -> void:
	_sprite_at(canvas, offset, key, colour, feet - Vector2(0.0, half_height), left)


func _sprite_at(canvas: CanvasItem, offset: Vector2, key: String, colour: Color, centre: Vector2, left: bool) -> void:
	var sprite = _sprites[key]
	sprite.draw(canvas, colour, centre + offset, CELL, OUTLINE, left)


func _draw_baby(canvas: CanvasItem, offset: Vector2, phase: float) -> void:
	if _baby_is_awake(phase):
		var bounce := absf(sin(_t * PI * 1.2)) * 2.5
		_sprite(canvas, offset, "wake", MOLE_BLUE, _wind(Vector2(BABY_X, BABY_FEET)) - Vector2(0.0, bounce), false, 7.0)
	else:
		var key := "sleep_a" if fposmod(_t, 3.0) < 1.5 else "sleep_b"
		_sprite(canvas, offset, key, MOLE_BLUE, _wind(Vector2(BABY_X, BABY_FEET)), false, 7.0)


func _draw_digger(canvas: CanvasItem, offset: Vector2, dig: float) -> void:
	var scraping := _is_scraping(dig)
	var key := "dig_a"
	if scraping and int(dig / 0.22) % 2 == 1:
		key = "dig_b"
	_sprite(canvas, offset, key, MOLE_BLUE, _wind(Vector2(DIG_X, DIG_FEET)), true, 10.0)
	if not scraping:
		return
	for start in [0.0, 3.6]:
		for k in range(10):
			var age: float = dig - (float(start) + float(k) * 0.22)
			if age < 0.0 or age >= 0.7:
				continue
			var n1 := RootArt.noise(61, k)
			var n2 := RootArt.noise(67, k)
			var at := _wind(Vector2(DIG_X - 12.0, 427.0)) + Vector2(-(30.0 + 10.0 * n1), -(60.0 + 12.0 * n2)) * age + Vector2(0.0, 260.0) * age * age
			at.y = minf(at.y, _wind(Vector2(at.x, DIG_FEET)).y - 1.0)
			canvas.draw_rect(Rect2(at + offset - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), CLOD)


func _draw_beetles(canvas: CanvasItem, offset: Vector2, phase: float, pose: Dictionary, surface: Callable) -> void:
	var grass := Vector2(BEETLE_X, float(surface.call(BEETLE_X)) - 3.0)
	var pile := _wind(Vector2(2300.0, 405.0))
	if phase >= 12.5 and phase < 16.5:
		_sprite_at(canvas, offset, "beetle", Color.WHITE, grass, false)
	elif phase >= 16.5 and phase < 25.0:
		var mouth := _mouth(pose)
		var at := grass.lerp(mouth, clampf((phase - 16.5) / 0.5, 0.0, 1.0))
		_sprite_at(canvas, offset, "beetle", Color.WHITE, at, false)
	elif phase >= 25.0 or phase < 12.5:
		_sprite_at(canvas, offset, "beetle", Color.WHITE, pile, false)


# A worm is pulled from the grass by the first forager, then eaten.
func _draw_worm(canvas: CanvasItem, offset: Vector2, phase: float, pose: Dictionary, surface: Callable) -> void:
	if phase < 18.5 or phase >= 20.4:
		return
	var k := 1.0
	if phase < 19.2:
		k = (phase - 18.5) / 0.7
	elif phase >= 19.5:
		k = 1.0 - (phase - 19.5) / 0.9
	k = clampf(k, 0.0, 1.0)
	var mouth := _mouth(pose)
	var ground_x := mouth.x - 16.0
	var ground := Vector2(ground_x, float(surface.call(ground_x)) + 2.0)
	var tip := ground.lerp(mouth, k)
	var bend := ground.lerp(tip, 0.5) + Vector2(sin(_t * 10.0) * 2.0, 0.0)
	var line := PackedVector2Array([ground, bend, tip])
	canvas.draw_polyline(_moved(line, offset), WORM_DARK, 4.0)
	canvas.draw_polyline(_moved(line, offset), WORM, 2.0)


func _draw_crumbs(canvas: CanvasItem, offset: Vector2, phase: float, pose: Dictionary) -> void:
	if phase < 19.5 or phase >= 23.0:
		return
	var mouth := _mouth(pose)
	for k in range(5):
		var age: float = phase - (19.5 + float(k) * 0.45)
		if age < 0.0 or age >= 0.7:
			continue
		var n1 := RootArt.noise(71, k)
		var n2 := RootArt.noise(79, k)
		var at := mouth + Vector2(-(30.0 + 10.0 * n1), -(40.0 + 10.0 * n2)) * age + Vector2(0.0, 240.0) * age * age
		at.y = minf(at.y, float((pose["feet"] as Vector2).y) - 1.0)
		canvas.draw_rect(Rect2(at + offset - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), CRUMB)


static func _moved(points: PackedVector2Array, offset: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point in points:
		out.append(point + offset)
	return out


static func _fill(canvas: CanvasItem, offset: Vector2, points: PackedVector2Array, colour: Color) -> void:
	canvas.draw_colored_polygon(_moved(points, offset), colour)


# A rough, irregular blob for earth, roots and glows. Never self-crossing.
static func _blob(centre: Vector2, radius: Vector2, seed_value: int, wobble: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in range(14):
		var angle := TAU * float(k) / 14.0
		var scale := 1.0 + wobble * RootArt.noise(seed_value, k)
		pts.append(centre + Vector2(cos(angle) * radius.x, sin(angle) * radius.y) * scale)
	return pts


# A crumbly heap on the grass, with a lip; its top is where the shaft opens.
static func _mound(canvas: CanvasItem, offset: Vector2, surface: Callable, x0: float, half: float, height: float, seed_value: int) -> void:
	_fill(canvas, offset, _mound_outline(surface, x0, half + 1.0, height + 2.0, seed_value), MOUND_RIM)
	_fill(canvas, offset, _mound_outline(surface, x0, half, height, seed_value), MOUND)
	for k in range(6):
		var x := x0 + RootArt.noise(seed_value + 3, k) * half * 0.8
		var lift := height * (0.25 + 0.4 * (RootArt.noise(seed_value + 5, k) * 0.5 + 0.5))
		var y := float(surface.call(x)) - lift
		canvas.draw_rect(Rect2(Vector2(x, y) + offset - Vector2(1.5, 1.25), Vector2(3.0, 2.5)), MOUND_CRUMB)


static func _mound_outline(surface: Callable, x0: float, half: float, height: float, seed_value: int) -> PackedVector2Array:
	var steps := 12
	var outline := PackedVector2Array()
	for k in range(steps + 1):
		var u := float(k) / float(steps)
		var x := x0 - half + 2.0 * half * u
		var lift := height * pow(sin(PI * u), 0.7) * (1.0 + 0.16 * RootArt.noise(seed_value, k))
		outline.append(Vector2(x, float(surface.call(x)) - lift))
	for k in range(steps, -1, -1):
		var x := x0 - half + 2.0 * half * float(k) / float(steps)
		outline.append(Vector2(x, float(surface.call(x)) + 1.0))
	return outline


static func _opening(canvas: CanvasItem, offset: Vector2, x0: float, surface: Callable) -> void:
	var y := float(surface.call(x0)) - SHAFT_INSET
	_fill(canvas, offset, _blob(Vector2(x0, y), Vector2(7.0, 3.6), 131, 0.12), HOLE_RIM)
	_fill(canvas, offset, _blob(Vector2(x0, y + 0.4), Vector2(5.6, 2.6), 133, 0.12), OPENING)


static func _bed(canvas: CanvasItem, offset: Vector2) -> void:
	_fill(canvas, offset, _blob(_wind(Vector2(2070.0, 409.0)), Vector2(25.0, 6.0), 139, 0.2), STRAW.darkened(0.35))
	_fill(canvas, offset, _blob(_wind(Vector2(2070.0, 408.0)), Vector2(22.0, 4.2), 140, 0.2), STRAW)
	for k in range(16):
		var from := _wind(Vector2(2049.0 + k * 2.8, 408.0 + 2.0 * RootArt.noise(141, k)))
		var lean := Vector2(5.5, -2.5 + 3.0 * RootArt.noise(143, k)) * (1.0 if k % 2 == 0 else -1.0)
		canvas.draw_line(from + offset, from + lean + offset, STRAW_LIGHT if k % 3 != 0 else STRAW.darkened(0.2), 1.0)
	for k in range(4):
		RootArt.leaf(canvas, _wind(Vector2(2052.0 + k * 12.0, 411.0)) + offset, -0.5 + 0.7 * RootArt.noise(145, k), 0.8)


static func _larder_pile(canvas: CanvasItem, offset: Vector2) -> void:
	for worm in range(4):
		var line := PackedVector2Array()
		for step in range(7):
			line.append(_wind(Vector2(2329.0 + worm * 3.0 + step * 2.4, 410.0 - worm * 2.4 + 1.9 * sin(step * 1.7 + worm * 2.0))) + offset)
		canvas.draw_polyline(line, WORM_DARK, 4.0)
		canvas.draw_polyline(line, WORM.lightened(0.05 * worm), 2.2)
	for k in range(6):
		_fill(canvas, offset, _blob(_wind(Vector2(2309.0 + k * 2.6, 410.5 - 2.0 * (k % 2))), Vector2(2.2, 1.6), 151 + k, 0.2), SEED.darkened(0.12 * (k % 3)))


static func _root(canvas: CanvasItem, offset: Vector2, top: Vector2, length: float, seed_value: int) -> void:
	var line := PackedVector2Array()
	for k in range(4):
		var u := float(k) / 3.0
		line.append(top + Vector2(RootArt.noise(seed_value, k) * 1.5 + u * 1.0, u * length))
	canvas.draw_polyline(_moved(line, offset), ROOT, 2.6)
	canvas.draw_polyline(_moved(line, offset), ROOT_LIGHT, 1.0)


static func _pebble(canvas: CanvasItem, offset: Vector2, at: Vector2, size: float, seed_value: int) -> void:
	_fill(canvas, offset, _blob(at, Vector2(size, size * 0.7), seed_value, 0.15), PEBBLE)
	_fill(canvas, offset, _blob(at + Vector2(-0.6, -0.8), Vector2(size * 0.5, size * 0.3), seed_value + 1, 0.1), PEBBLE_LIGHT)


# Softly glowing lamp: two translucent halos under a small cap on a stem.
static func _mushroom(canvas: CanvasItem, offset: Vector2, foot: Vector2, seed_value: int) -> void:
	var lamp := foot + Vector2(0.0, -7.0)
	_fill(canvas, offset, _blob(lamp, Vector2(18.0, 16.0), seed_value, 0.1), GLOW)
	_fill(canvas, offset, _blob(lamp, Vector2(10.0, 9.0), seed_value + 1, 0.1), GLOW_STRONG)
	_fill(canvas, offset, PackedVector2Array([foot + Vector2(-1.5, 0.0), foot + Vector2(1.5, 0.0), foot + Vector2(1.0, -6.0), foot + Vector2(-1.0, -6.0)]), STEM)
	_fill(canvas, offset, _blob(foot + Vector2(0.0, -7.0), Vector2(6.0, 4.0), seed_value + 2, 0.1), CAP)
	_fill(canvas, offset, _blob(foot + Vector2(0.0, -5.5), Vector2(4.5, 1.6), seed_value + 3, 0.1), CAP_DARK)
