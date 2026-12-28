extends RefCounted
# Stat zones: a soft tint of ground, stat-specific decoration, slow motes and a small sign.
# Randomness goes through RootArt.noise so nothing shimmers between frames.

const RootArt := preload("res://scripts/root_art.gd")

const MOTE_COUNT := 8
# The sign's footprint; decoration is pushed out of it so the label stays readable.
const CALM_HALF := Vector2(104.0, 34.0)
const CREAM := Color("#fff1bc")
const OUTLINE := Color("#08110f")
const GREY := Color("#8f8476")
const GREY_DEEP := Color("#5a4d40")
const GREY_TEXT := Color("#a89d89")
const GREY_NOTE := Color("#6f6558")
const EMBER_CORE := Color("#ffb06a")
const EMBER_DARK_COLOR := Color("#4a1610")
const WATER := Color("#2a5f7c")
const WATER_DEEP := Color("#143247")
const SHINE := Color("#d8f0ff")
const VEIN_DARK := Color("#4f3812")
const QUARTZ := Color("#f3ead2")
const MOSS_DARK := Color("#2a4a2e")
const FERN_INK := Color("#4f5e26")
const STONE_DARK := Color("#2e1d44")
const PLAQUE := Color("#17110d")
const TWIG_DARK := Color("#3c2430")
const SAP_DARK := Color("#3b2512")
const BLOSSOM_GOLD := Color("#f0c05a")
const BLOSSOM_DOT := Color("#9a5f16")
const INSECT_INK := Color("#1d1209")
const PINE_DARK := Color("#3d3024")
const CONE_BROWN := Color("#7a4a28")
const CONE_DARK := Color("#4a2a14")
const MAPLE_RED := Color("#b8322a")
const MAPLE_VEIN := Color("#ffe3a0")
const BARK_DARK := Color("#2b1a10")
const WOOD_LIGHT := Color("#e0b07a")
const HEART_DARK := Color("#4a2612")
const THORN_INK := Color("#6a4670")
const BERRY_BLOOM := Color("#d9d8f5")
const LEAF_SLOE := Color("#3f5a3a")
const BIRCH_CREAM := Color("#f1ecdf")
const BIRCH_SHADE := Color("#b9b1a0")
const BIRCH_MARK := Color("#3a332e")
const BIRCH_PEACH := Color("#e2b88e")
const LEAF_GREEN := Color("#adc04c")
const LEAF_LIME := Color("#ece07a")
const FOAM := Color("#f2fbf6")
const TURQUOISE := Color("#5cc3bd")
const SAND_LIGHT := Color("#f6e4b4")
const SAND_DARK := Color("#c79a5c")
const SCALLOP_PINK := Color("#f0b7a4")
const SCALLOP_CREAM := Color("#fbead0")
const STARFISH := Color("#e8794a")
const COCONUT_BROWN := Color("#6b4427")
const GINKGO_PALE := Color("#f3d46b")
const GINKGO_DEEP := Color("#c99a2e")
const BRONZE := Color("#a8761f")
const BELL_GOLD := Color("#e2b23c")
const BELL_LIGHT := Color("#f7dc83")
const PATINA := Color("#6f9a7a")
# Outline of a temple bell, right half from the top loop seat to the flared rim (height units).
const BELL_RIGHT: Array[Vector2] = [
	Vector2(0.0, -0.44), Vector2(0.14, -0.43), Vector2(0.24, -0.36), Vector2(0.3, -0.24),
	Vector2(0.31, 0.12), Vector2(0.36, 0.26), Vector2(0.46, 0.4), Vector2(0.5, 0.45),
]


# ---------------------------------------------------------------- still ground

static func zone(canvas: CanvasItem, center: Vector2, falloff: Vector2, stats: Array, colors: Array, seed_value: int) -> void:
	var n := mini(stats.size(), colors.size())
	if n == 0:
		return
	var scale := _scale(falloff)
	var share := 1.0 / float(n)
	var b := _batch()
	_base(b, center, falloff, _mix(colors, n), seed_value)
	_pebbles(b, center, falloff, colors, n, seed_value, scale)
	for i in n:
		_decorate(b, String(stats[i]), center, falloff, _stat_seed(seed_value, i), _col(colors, i), scale, share)
	_flush(canvas, b)


static func _decorate(b: Dictionary, stat: String, center: Vector2, falloff: Vector2, seed_value: int, col: Color, scale: float, share: float) -> void:
	match stat:
		"DAMAGE":
			_damage(b, center, falloff, seed_value, col, scale, share)
		"MOVEMENT":
			_movement(b, center, falloff, seed_value, col, scale, share)
		"ATTACK SPEED":
			_speed(b, center, falloff, seed_value, col, scale, share)
		"HEALTH":
			_health(b, center, falloff, seed_value, col, scale, share)
		"EVASION":
			_evasion(b, center, falloff, seed_value, col, scale, share)
		"MOMENTUM":
			_momentum(b, center, falloff, seed_value, col, scale, share)
		"BLOSSOM":
			_blossom(b, center, falloff, seed_value, col, scale, share)
		"SAP":
			_sap(b, center, falloff, seed_value, col, scale, share)
		"NEEDLES":
			_needles(b, center, falloff, seed_value, col, scale, share)
		"AUTUMN":
			_autumn(b, center, falloff, seed_value, col, scale, share)
		"HEARTWOOD":
			_heartwood(b, center, falloff, seed_value, col, scale, share)
		"SLOE":
			_sloe(b, center, falloff, seed_value, col, scale, share)
		"SILVER":
			_silver(b, center, falloff, seed_value, col, scale, share)
		"SHORE":
			_shore(b, center, falloff, seed_value, col, scale, share)
		"AGES":
			_ages(b, center, falloff, seed_value, col, scale, share)


# Soft tint: centre about 0.30 alpha, fading to nothing at a wobbly edge.
static func _base(b: Dictionary, center: Vector2, falloff: Vector2, col: Color, seed_value: int) -> void:
	var sides := 30
	var radii := [0.36, 0.7, 1.0]
	var alphas := [0.22, 0.09, 0.0]
	var centre_index: int = b["p"].size()
	_add_vertex(b, center, _a(col, 0.30))
	var rings: Array = []
	for r_i in radii.size():
		rings.append(b["p"].size())
		var edge_jitter := 0.05 if r_i < 2 else 0.12
		for s in sides:
			var a := TAU * float(s) / float(sides)
			var jitter := 1.0 + edge_jitter * RootArt.noise(seed_value, 500 + r_i * 64 + s)
			var rr: float = radii[r_i] * jitter
			_add_vertex(b, center + Vector2(cos(a) * falloff.x, sin(a) * falloff.y) * rr, _a(col, alphas[r_i]))
	var first_ring: int = rings[0]
	for s in sides:
		var s1 := (s + 1) % sides
		_tri_index(b, centre_index, first_ring + s, first_ring + s1)
	for r_i in range(radii.size() - 1):
		var inner: int = rings[r_i]
		var outer: int = rings[r_i + 1]
		for s in sides:
			var s1 := (s + 1) % sides
			_tri_index(b, inner + s, inner + s1, outer + s)
			_tri_index(b, inner + s1, outer + s1, outer + s)


# A broken ring of small stones in the zone colour, sitting on the ellipse edge.
static func _pebbles(b: Dictionary, center: Vector2, falloff: Vector2, colors: Array, n: int, seed_value: int, scale: float) -> void:
	var count := 52
	for k in count:
		if RootArt.noise(seed_value, 900 + k) < -0.35:
			continue
		var a := TAU * float(k) / float(count) + 0.08 * RootArt.noise(seed_value, 1000 + k)
		var rr := 0.94 + 0.05 * RootArt.noise(seed_value, 1100 + k)
		var p := center + Vector2(cos(a) * falloff.x, sin(a) * falloff.y) * rr
		var col := _col(colors, k % n)
		var size := (2.4 + 1.8 * _r(seed_value, 1200 + k)) * scale
		_blob(b, p + Vector2(0.0, 0.6 * scale), Vector2(size + 0.8, size * 0.7 + 0.8), _a(OUTLINE, 0.55), seed_value + k * 3, 6)
		_blob(b, p, Vector2(size, size * 0.7), _a(col.darkened(0.2), 0.8), seed_value + k * 3 + 1, 6)
		_blob(b, p + Vector2(-size * 0.25, -size * 0.3), Vector2(size * 0.5, size * 0.32), _a(col.lightened(0.35), 0.55), seed_value + k * 3 + 2, 5)


# Each stat has its own overall pattern, so a zone can be told apart by shape alone.
# Everything starts bright near the middle and thins out towards the edge.

# Glowing cracks spread from the middle like cooling lava, with red crystals between them.
static func _damage(b: Dictionary, center: Vector2, falloff: Vector2, seed_value: int, col: Color, scale: float, share: float) -> void:
	var count := _count(9, share, scale)
	for k in count:
		var angle := TAU * (float(k) + 0.3 * RootArt.noise(seed_value, k)) / float(count)
		var reach := 0.68 + 0.24 * _r(seed_value, 20 + k)
		var crack := _radial(center, falloff, angle, 0.14, reach, 9, 0.13, seed_value + k * 17)
		_ember_crack(b, crack, scale, 1.0, col)
		for fork in 2:
			var from: int = 3 + fork * 2
			var turn := 0.34 if (k + fork) % 2 == 0 else -0.34
			var along := lerpf(0.14, reach, float(from) / 8.0)
			var branch := _radial(center, falloff, angle + turn, along + 0.06, minf(along + 0.24, 0.95), 4, 0.08, seed_value + k * 31 + fork)
			branch.push_front(crack[from])
			_ember_crack(b, branch, scale, 0.55, col)
	for k in _count(8, share, scale):
		var angle := TAU * (float(k) + 0.5 + 0.25 * RootArt.noise(seed_value, 60 + k)) / float(_count(8, share, scale))
		var far := 0.36 + 0.42 * _r(seed_value, 70 + k)
		_crystals(b, _ellipse_at(center, falloff, angle, far), (1.25 - far * 0.6) * scale, Color("#e0745a"), Color("#8f3326"), seed_value + k * 7)


static func _ember_crack(b: Dictionary, path: Array, scale: float, strength: float, col: Color) -> void:
	_band(b, path, 16.0 * scale * strength, 3.0 * scale, _a(col, 0.2), _a(col, 0.0))
	_band(b, path, 6.5 * scale * strength, 1.4 * scale, Color(EMBER_DARK_COLOR, 0.95), Color(EMBER_DARK_COLOR, 0.35))
	_band(b, path, 3.0 * scale * strength, 0.6 * scale, EMBER_CORE, _a(col, 0.45))


# Groundwater runs across the zone in long currents, with still pools along the way.
static func _movement(b: Dictionary, center: Vector2, falloff: Vector2, seed_value: int, col: Color, scale: float, share: float) -> void:
	var lanes := _count(9, share, scale)
	for k in lanes:
		var path := _stream(center, falloff, seed_value, k, lanes)
		var strength := 1.0 - 0.6 * absf(_lane_height(k, lanes))
		_band(b, path, 15.0 * scale, 15.0 * scale, _a(WATER_DEEP, 0.6 * strength), _a(WATER_DEEP, 0.6 * strength), true)
		_band(b, path, 9.0 * scale, 9.0 * scale, _a(WATER, 0.75 * strength), _a(WATER, 0.75 * strength), true)
		var crest: Array = []
		for point: Vector2 in path:
			crest.append(point + Vector2(0.0, -2.2 * scale))
		_band(b, crest, 2.4 * scale, 2.4 * scale, _a(col.lightened(0.25), 0.75 * strength), _a(col.lightened(0.25), 0.75 * strength), true)
	for k in _count(6, share, scale):
		var angle := TAU * (float(k) + 0.3 * RootArt.noise(seed_value, 40 + k)) / float(_count(6, share, scale))
		var at := _free(_ellipse_at(center, falloff, angle, 0.42 + 0.3 * _r(seed_value, 50 + k)), center)
		var size := (13.0 + 7.0 * _r(seed_value, 55 + k)) * scale
		_blob(b, at, Vector2(size + 2.5, size * 0.5 + 2.5), _a(OUTLINE, 0.5), seed_value + k, 12)
		_blob(b, at, Vector2(size, size * 0.5), _a(WATER, 0.95), seed_value + k, 12)
		_blob(b, at + Vector2(0.0, size * 0.08), Vector2(size * 0.66, size * 0.3), _a(col, 0.55), seed_value + k, 10)
		_blob(b, at + Vector2(-size * 0.3, -size * 0.16), Vector2(size * 0.24, size * 0.07), _a(SHINE, 0.9), seed_value + k, 6)


# Gold veins strike outwards like lightning, with quartz points beside them.
static func _speed(b: Dictionary, center: Vector2, falloff: Vector2, seed_value: int, col: Color, scale: float, share: float) -> void:
	var count := _count(8, share, scale)
	for k in count:
		var angle := TAU * (float(k) + 0.5 + 0.25 * RootArt.noise(seed_value, k)) / float(count)
		var reach := 0.7 + 0.22 * _r(seed_value, 20 + k)
		var bolt: Array = []
		for step in 8:
			var along := float(step) / 7.0
			var swing := (0.15 if step % 2 == 0 else -0.15) * (1.0 - 0.5 * along)
			bolt.append(_ellipse_at(center, falloff, angle + swing, lerpf(0.14, reach, along)))
		_band(b, bolt, 13.0 * scale, 3.0 * scale, _a(col, 0.2), _a(col, 0.0))
		_band(b, bolt, 6.5 * scale, 1.6 * scale, _a(VEIN_DARK, 0.95), _a(VEIN_DARK, 0.4))
		_band(b, bolt, 3.6 * scale, 0.8 * scale, _a(col.lightened(0.25), 1.0), _a(col, 0.5))
		var fork: Array = [bolt[4], _ellipse_at(center, falloff, angle + 0.3, reach * 0.74), _ellipse_at(center, falloff, angle + 0.2, reach * 0.88)]
		_band(b, fork, 4.0 * scale, 1.2 * scale, _a(VEIN_DARK, 0.9), _a(VEIN_DARK, 0.3))
		_band(b, fork, 2.0 * scale, 0.6 * scale, _a(col.lightened(0.2), 0.9), _a(col, 0.4))
	for k in _count(7, share, scale):
		var angle := TAU * (float(k) + 0.25 * RootArt.noise(seed_value, 60 + k)) / float(_count(7, share, scale))
		var far := 0.4 + 0.4 * _r(seed_value, 70 + k)
		_crystals(b, _free(_ellipse_at(center, falloff, angle, far), center), (1.15 - far * 0.5) * scale, QUARTZ, Color("#a8905a"), seed_value + k * 7)


# Moss gathers in the middle, and leafy runners with small flowers creep out of it.
static func _health(b: Dictionary, center: Vector2, falloff: Vector2, seed_value: int, col: Color, scale: float, share: float) -> void:
	for k in _count(26, share, scale):
		var angle := float(k) * 2.4 + 0.3 * RootArt.noise(seed_value, k)
		var far := 0.2 + 0.62 * sqrt(float(k) / 26.0)
		var at := _free(_ellipse_at(center, falloff, angle, far), center)
		var size := (17.0 - 11.0 * far + 2.0 * RootArt.noise(seed_value, 30 + k)) * scale
		_blob(b, at + Vector2(0.0, 1.5 * scale), Vector2(size * 1.25 + 1.5, size * 0.8 + 1.5), _a(OUTLINE, 0.45), seed_value + k, 9)
		_blob(b, at, Vector2(size * 1.25, size * 0.8), _a(MOSS_DARK, 0.95), seed_value + k, 9)
		_blob(b, at + Vector2(-0.12, -0.14) * size, Vector2(size * 0.9, size * 0.52), _a(col.darkened(0.25), 0.9), seed_value + k + 3, 8)
		for tuft in 3:
			var place := at + Vector2(RootArt.noise(seed_value, 90 + k * 3 + tuft) * 0.7, RootArt.noise(seed_value, 190 + k * 3 + tuft) * 0.35 - 0.15) * size
			_blob(b, place, Vector2(size * 0.2, size * 0.15), _a(col.lightened(0.2), 0.9), seed_value + tuft, 5)
	var runners := _count(7, share, scale)
	for k in runners:
		var angle := TAU * (float(k) + 0.3 * RootArt.noise(seed_value, 300 + k)) / float(runners)
		var vine: Array = []
		for step in 12:
			var along := float(step) / 11.0
			vine.append(_ellipse_at(center, falloff, angle + 0.75 * along + 0.07 * sin(along * 12.0), lerpf(0.24, 0.93, along)))
		_band(b, vine, 3.6 * scale, 1.2 * scale, _a(MOSS_DARK, 0.95), _a(MOSS_DARK, 0.5))
		_band(b, vine, 1.6 * scale, 0.6 * scale, _a(col, 0.9), _a(col, 0.5))
		for step in range(2, 12):
			var heading: float = (vine[step] - vine[step - 1]).angle() + (0.9 if step % 2 == 0 else -0.9)
			_leaf(b, vine[step], heading, (10.0 - 0.4 * step) * scale, col, 1.0 - 0.045 * step)
		if k % 2 == 0:
			var bloom: Vector2 = vine[7] + Vector2(3.0, -4.0) * scale
			for petal in 5:
				_blob(b, bloom + Vector2.RIGHT.rotated(TAU * petal / 5.0) * 3.2 * scale, Vector2.ONE * 2.3 * scale, Color("#f6d8d8", 0.9), petal, 6)
			_blob(b, bloom, Vector2.ONE * 1.7 * scale, Color("#f0c05a"), 1, 6)


# Fern fronds fan out from the middle through drifting mist.
static func _evasion(b: Dictionary, center: Vector2, falloff: Vector2, seed_value: int, col: Color, scale: float, share: float) -> void:
	for k in _count(7, share, scale):
		var start := RootArt.noise(seed_value, 200 + k) * PI
		var far := 0.34 + 0.08 * k
		var wisp: Array = []
		for step in 9:
			wisp.append(_ellipse_at(center, falloff, start + 0.16 * step, far + 0.03 * sin(step * 1.1)))
		# Thin layers, each narrower than the last, so the mist has no hard edge.
		for width: float in [42.0, 33.0, 25.0, 17.0, 9.0]:
			_band(b, wisp, width * scale, width * scale, _a(col.lightened(0.4), 0.035), _a(col.lightened(0.4), 0.035), true)
	var fronds := _count(9, share, scale)
	for k in fronds:
		var angle := TAU * (float(k) + 0.25 * RootArt.noise(seed_value, k)) / float(fronds)
		var reach := 0.66 + 0.24 * _r(seed_value, 20 + k)
		var lean := 0.34 if k % 2 == 0 else -0.34
		var stem: Array = []
		for step in 13:
			var along := float(step) / 12.0
			stem.append(_ellipse_at(center, falloff, angle + lean * along * along, lerpf(0.18, reach, along)))
		for step in range(1, 13):
			var along := float(step) / 12.0
			var heading: float = (stem[step] - stem[step - 1]).angle()
			var length := 25.0 * sin(PI * minf(0.98, 0.2 + along * 0.78)) * scale
			var tone := col.darkened(0.12 + 0.2 * along)
			_leaflet(b, stem[step], heading + 1.0, length, tone, 0.9 - 0.4 * along)
			_leaflet(b, stem[step], heading - 1.0, length, tone.darkened(0.22), 0.9 - 0.4 * along)
		_band(b, stem, 3.2 * scale, 1.0 * scale, _a(FERN_INK, 0.95), _a(FERN_INK, 0.6))


# Violet stones swirl outwards in three arms, large in the middle and small at the edge.
static func _momentum(b: Dictionary, center: Vector2, falloff: Vector2, seed_value: int, col: Color, scale: float, share: float) -> void:
	for arm in 3:
		var sweep: Array = []
		for step in 20:
			sweep.append(_arm_at(center, falloff, arm, float(step) / 19.0))
		for width: float in [44.0, 32.0, 20.0]:
			_band(b, sweep, width * scale, width * 0.5 * scale, _a(col, 0.08), _a(col, 0.03), true)
		_band(b, sweep, 9.0 * scale, 2.0 * scale, _a(STONE_DARK, 0.85), _a(STONE_DARK, 0.2))
		_band(b, sweep, 2.2 * scale, 0.8 * scale, _a(col.lightened(0.35), 0.8), _a(col, 0.2))
		var stones := _count(13, share, scale)
		for k in stones:
			var along := (float(k) + 0.5 + 0.3 * RootArt.noise(seed_value, arm * 40 + k)) / float(stones)
			var side := 11.0 * RootArt.noise(seed_value, 200 + arm * 40 + k) * scale
			var at := _arm_at(center, falloff, arm, along) + Vector2(side, -side)
			var size := lerpf(8.5, 3.0, along) * (1.0 + 0.2 * RootArt.noise(seed_value, 400 + arm * 40 + k)) * scale
			_blob(b, at + Vector2(0.5, 1.0) * scale, Vector2(size + 1.6, size * 0.8 + 1.6), _a(OUTLINE, 0.7), seed_value + k, 8)
			_blob(b, at, Vector2(size, size * 0.8), _a(col.darkened(0.3), 0.95), seed_value + k, 8)
			_blob(b, at + Vector2(-0.18, -0.2) * size, Vector2(size * 0.62, size * 0.42), _a(col.lightened(0.18), 0.9), seed_value + k + 5, 7)
			_blob(b, at + Vector2(-0.32, -0.34) * size, Vector2(size * 0.2, size * 0.14), Color(1.0, 0.95, 1.0, 0.7), seed_value, 5)


# How far a point is along one of the three spiral arms, 0 near the middle and 1 at the edge.
static func _arm_at(center: Vector2, falloff: Vector2, arm: int, along: float) -> Vector2:
	return _ellipse_at(center, falloff, TAU * arm / 3.0 + 3.0 * along, lerpf(0.16, 0.92, along))


static func _ellipse_at(center: Vector2, falloff: Vector2, angle: float, far: float) -> Vector2:
	return center + Vector2(cos(angle) * falloff.x, sin(angle) * falloff.y) * far


# A jagged line from near the middle outwards.
static func _radial(center: Vector2, falloff: Vector2, angle: float, from: float, to: float, points: int, jitter: float, seed_value: int) -> Array:
	var path: Array = []
	for step in points:
		var along := lerpf(from, to, float(step) / float(points - 1))
		path.append(_ellipse_at(center, falloff, angle + jitter * RootArt.noise(seed_value, step), along))
	return path


# Three faceted points growing from one spot, the middle one tallest.
static func _crystals(b: Dictionary, base: Vector2, size: float, light: Color, dark: Color, seed_value: int) -> void:
	_blob(b, base + Vector2(0.0, 1.0) * size, Vector2(13.0, 5.0) * size, _a(OUTLINE, 0.5), seed_value, 9)
	for shard in [[-0.62, 17.0, -5.0], [0.58, 14.0, 5.5], [0.06, 25.0, 0.0]]:
		var up := Vector2.UP.rotated(shard[0] + 0.14 * RootArt.noise(seed_value, 5))
		var out := up.orthogonal() * -3.6 * size
		var foot := base + Vector2(shard[2], 1.0) * size
		var tip: Vector2 = foot + up * shard[1] * size
		var shoulder: Vector2 = foot + up * shard[1] * 0.68 * size
		var rim := up * 1.8 * size
		_fan(b, [foot - out * 1.45, shoulder - out * 1.45, tip + rim, shoulder + out * 1.45, foot + out * 1.45], _a(OUTLINE, 0.9))
		# Light falls from the left, so the left face is pale and the right one deep.
		var left := out if out.x < 0.0 else -out
		_fan(b, [foot + left, shoulder + left, tip, shoulder + left * -0.1, foot + left * -0.1], light)
		_fan(b, [foot + left * -0.1, shoulder + left * -0.1, tip, shoulder - left, foot - left], dark)


static func _leaf(b: Dictionary, stem: Vector2, angle: float, length: float, col: Color, alpha: float) -> void:
	var along := Vector2.RIGHT.rotated(angle) * length
	var across := along.orthogonal() * 0.36
	_tri1(b, stem, stem + along * 0.5 + across, stem + along, _a(col.lightened(0.1), alpha))
	_tri1(b, stem, stem + along, stem + along * 0.5 - across, _a(col.darkened(0.3), alpha))


static func _leaflet(b: Dictionary, stem: Vector2, angle: float, length: float, col: Color, alpha: float) -> void:
	var along := Vector2.RIGHT.rotated(angle) * length
	var across := along.normalized().orthogonal() * maxf(1.0, length * 0.13)
	_tri1(b, stem - across * 0.4, stem + along * 0.4 + across, stem + along, _a(col, alpha))
	_tri1(b, stem - across * 0.4, stem + along, stem + along * 0.4 - across, _a(col.darkened(0.15), alpha))


# Cherry blossoms on a thin dark twig that winds across the zone, with loose petals around it.
static func _blossom(b: Dictionary, center: Vector2, falloff: Vector2, seed_value: int, col: Color, scale: float, share: float) -> void:
	var twig: Array = []
	for step in 16:
		twig.append(_twig_at(center, falloff, float(step) / 15.0))
	_band(b, twig, 2.8 * scale, 1.2 * scale, _a(TWIG_DARK, 0.95), _a(TWIG_DARK, 0.85))
	# Short side twigs branch off the main one, alternating below and above.
	var branches := 4 + floori(_r(seed_value, 400) * 2.99)
	for k in branches:
		var t := clampf((float(k) + 0.5) / float(branches) + 0.04 * RootArt.noise(seed_value, 410 + k), 0.05, 0.95)
		var start := _twig_at(center, falloff, t)
		var side_angle := (0.8 if k % 2 == 0 else -0.8) + 0.3 * RootArt.noise(seed_value, 420 + k)
		var reach := (34.0 + 16.0 * _r(seed_value, 430 + k)) * scale
		var branch: Array = []
		for step in 5:
			var along := float(step) / 4.0
			branch.append(start + Vector2.RIGHT.rotated(side_angle) * reach * along + Vector2(0.0, 2.0 * scale * sin(along * PI)))
		_band(b, branch, 1.8 * scale, 0.6 * scale, _a(TWIG_DARK, 0.9), _a(TWIG_DARK, 0.7))
	# Flowers sit on the twig: big near the middle, small at the edges.
	var flowers := _count(9, share, scale)
	for k in flowers:
		var t := (float(k) + 0.5 + 0.2 * RootArt.noise(seed_value, 500 + k)) / float(flowers)
		var middle := 1.0 - absf(t * 2.0 - 1.0)
		var radius := lerpf(9.0, 17.0, middle) * scale
		var at := _keep_clear(_twig_at(center, falloff, clampf(t, 0.02, 0.98)), center, radius)
		var spin := TAU * _r(seed_value, 540 + k)
		# Dark outlines go underneath every petal first.
		for p in 5:
			var dir := Vector2.UP.rotated(spin + TAU * float(p) / 5.0)
			_blob(b, at + dir * radius * 0.5 + Vector2(0.0, 0.8 * scale), Vector2(radius * 0.54, radius * 0.5), _a(OUTLINE, 0.5), seed_value + k * 9 + p, 8)
		for p in 5:
			var dir := Vector2.UP.rotated(spin + TAU * float(p) / 5.0)
			var petal := at + dir * radius * 0.5
			# Darker outer edge, lighter inner face pulled toward the centre.
			_blob(b, petal, Vector2(radius * 0.5, radius * 0.46), _a(col.darkened(0.12), 0.95), seed_value + k * 9 + p, 8)
			_blob(b, petal - dir * radius * 0.12, Vector2(radius * 0.36, radius * 0.34), _a(col, 0.95), seed_value + k * 9 + p + 3, 7)
		_blob(b, at, Vector2(radius * 0.3, radius * 0.3), _a(BLOSSOM_GOLD, 1.0), seed_value + k, 7)
		for q in 3:
			var dot := at + Vector2.RIGHT.rotated(TAU * float(q) / 3.0 + spin) * radius * 0.14
			_blob(b, dot, Vector2.ONE * radius * 0.07, _a(BLOSSOM_DOT, 0.95), seed_value + k * 3 + q, 5)
	# Loose petals drift around the zone and thin out towards the edge.
	for k in _count(24, share, scale):
		var at := _spot(center, falloff, seed_value + 700, k, 1.0)
		var edge := clampf(((at - center) / falloff).length(), 0.0, 1.0)
		var fade := lerpf(0.9, 0.15, edge)
		var size := (3.4 + 1.6 * _r(seed_value, 720 + k)) * scale
		_blob(b, at + Vector2(0.0, 0.6 * scale), Vector2(size + 0.7, size * 0.65 + 0.7), _a(OUTLINE, 0.35 * fade), seed_value + k, 6)
		_blob(b, at, Vector2(size, size * 0.7), _a(col, fade), seed_value + k, 6)
		_blob(b, at + Vector2(-0.2, -0.15) * size, Vector2(size * 0.5, size * 0.35), _a(col.lightened(0.3), fade * 0.8), seed_value + k + 2, 5)


# Amber sap runs in veins from the edge toward the middle, with drops and a few lumps.
static func _sap(b: Dictionary, center: Vector2, falloff: Vector2, seed_value: int, col: Color, scale: float, share: float) -> void:
	var veins := _count(6, share, scale)
	var paths: Array = []
	for k in veins:
		var base := TAU * (float(k) + 0.3 * RootArt.noise(seed_value, 600 + k)) / float(veins)
		var vein: Array = []
		for step in 22:
			var along := float(step) / 21.0
			# The sign covers the middle, so the veins run in under it without bending away.
			vein.append(_ellipse_at(center, falloff, base + 0.26 * sin(along * PI * 2.2 + float(k)), lerpf(0.94, 0.2, along)))
		paths.append(vein)
		# Dark channel first, then a glowing core that is brighter towards the middle.
		_band(b, vein, 5.0 * scale, 12.0 * scale, _a(SAP_DARK, 0.5), _a(SAP_DARK, 0.95))
		_band(b, vein, 2.0 * scale, 7.0 * scale, _a(col.darkened(0.35), 0.6), _a(col, 0.95))
		_band(b, vein, 0.6 * scale, 2.4 * scale, _a(col, 0.4), _a(col.lightened(0.5), 0.9))
	for d in _count(12, share, scale):
		var vein: Array = paths[d % veins]
		var index := clampi(roundi(lerpf(0.15, 0.9, _r(seed_value, 650 + d)) * 21.0), 0, 21)
		var at: Vector2 = vein[index] + Vector2(0.0, -1.5 * scale)
		var size := (4.0 + 4.0 * _r(seed_value, 700 + d)) * scale
		_blob(b, at + Vector2(0.0, 0.8 * scale), Vector2(size + 0.9, size + 0.9), _a(SAP_DARK, 0.95), seed_value + d * 4, 8)
		_blob(b, at, Vector2(size, size), _a(col.darkened(0.1), 0.95), seed_value + d * 4 + 1, 8)
		_blob(b, at + Vector2(0.0, size * 0.35), Vector2(size * 0.8, size * 0.5), _a(col.lightened(0.3), 0.9), seed_value + d * 4 + 2, 7)
		_blob(b, at + Vector2(-0.35, -0.4) * size, Vector2(size * 0.28, size * 0.22), Color(1.0, 0.98, 0.92, 0.9), seed_value + d * 4 + 3, 5)
	# Larger amber lumps; the first one holds a small dark insect.
	for k in _count(3, share, scale):
		var at := _spot(center, falloff, seed_value + 800, k, 1.0)
		var size := (12.0 + 3.0 * _r(seed_value, 820 + k)) * scale
		var radii := Vector2(size, size * 0.8)
		_blob(b, at + Vector2(0.4, 1.0) * scale, radii + Vector2(1.4, 1.4), _a(OUTLINE, 0.6), seed_value + k * 5, 9)
		_blob(b, at, radii, _a(col.darkened(0.05), 0.95), seed_value + k * 5 + 1, 9)
		_blob(b, at + Vector2(-0.2, -0.25) * size, radii * 0.5, _a(col.lightened(0.35), 0.85), seed_value + k * 5 + 2, 7)
		_blob(b, at + Vector2(-0.3, -0.35) * size, Vector2(size * 0.22, size * 0.16), Color(1.0, 0.98, 0.9, 0.9), seed_value + k * 5 + 3, 5)
		if k == 0:
			var body := at + Vector2(0.15, 0.2) * size
			_blob(b, body, Vector2(size * 0.26, size * 0.17), _a(INSECT_INK, 0.95), seed_value + 900, 6)
			_blob(b, body + Vector2(size * 0.24, 0.0), Vector2(size * 0.13, size * 0.13), _a(INSECT_INK, 0.95), seed_value + 901, 6)
			_blob(b, body + Vector2(-size * 0.3, 0.0), Vector2(size * 0.16, size * 0.12), _a(INSECT_INK, 0.95), seed_value + 902, 6)


# A point along the winding twig: t runs from the left edge (0) to the right edge (1).
# The twig dips below the middle so it runs under the sign instead of through it.
static func _twig_at(center: Vector2, falloff: Vector2, t: float) -> Vector2:
	var x := lerpf(-0.92, 0.92, t)
	var y := 0.3 + 0.07 * sin(t * TAU * 1.5)
	return center + Vector2(x * falloff.x, y * falloff.y)


# Like _free, but keeps a whole round thing of the given reach clear of the sign.
static func _keep_clear(p: Vector2, center: Vector2, reach: float) -> Vector2:
	var half := CALM_HALF + Vector2(reach, reach)
	var dx := p.x - center.x
	var dy := p.y - center.y
	if absf(dx) >= half.x or absf(dy) >= half.y:
		return p
	var side := 1.0 if dy >= 0.0 else -1.0
	return Vector2(p.x, center.y + side * half.y)


# Fraction of the way from the sign (0) to the rim (1).
static func _edge(p: Vector2, center: Vector2, falloff: Vector2) -> float:
	return clampf(((p - center) / falloff).length(), 0.0, 1.0)


# A filled ellipse at any angle, drawn as a fan into the batch.
static func _oval(b: Dictionary, at: Vector2, radii: Vector2, rot: float, col: Color) -> void:
	var pts: Array = []
	for q in 12:
		var a := TAU * float(q) / 12.0
		pts.append(at + Vector2(cos(a) * radii.x, sin(a) * radii.y).rotated(rot))
	_fan(b, pts, col)


# Half of a maple leaf's outline, from the top point down to the stem.
const MAPLE_HALF: Array[Vector2] = [
	Vector2(0.0, -1.0), Vector2(0.2, -0.42), Vector2(0.5, -0.62), Vector2(0.95, -0.42),
	Vector2(0.55, -0.02), Vector2(0.72, 0.42), Vector2(0.2, 0.34), Vector2(0.06, 0.8),
]
# Where the veins end, before turning and scaling.
const MAPLE_TIPS: Array[Vector2] = [
	Vector2(0.0, -0.85), Vector2(0.8, -0.38), Vector2(-0.8, -0.38), Vector2(0.58, 0.34), Vector2(-0.58, 0.34),
]


# Shared by the decoration, the mote and the icon.
static func _maple_outline(center: Vector2, radius: float, angle: float) -> Array:
	var pts: Array = []
	for point in MAPLE_HALF:
		pts.append(center + (point * radius).rotated(angle))
	for q in range(MAPLE_HALF.size() - 1, 0, -1):
		pts.append(center + (MAPLE_HALF[q] * Vector2(-radius, radius)).rotated(angle))
	return pts


static func _leaf_tone(col: Color, k: int) -> Color:
	if k % 3 == 1:
		return col.lerp(MAPLE_RED, 0.45)
	if k % 3 == 2:
		return col.lerp(BLOSSOM_GOLD, 0.5)
	return col


# Fallen pine sprigs, pine cones and loose needles, thinning out towards the rim.
static func _needles(b: Dictionary, center: Vector2, falloff: Vector2, seed_value: int, col: Color, scale: float, share: float) -> void:
	for k in _count(10, share, scale):
		var at := _keep_clear(_spot(center, falloff, seed_value + 100, k, 0.9), center, 24.0 * scale)
		var fade := lerpf(0.95, 0.4, _edge(at, center, falloff))
		var along := Vector2.RIGHT.rotated(TAU * _r(seed_value, 310 + k))
		var twig_len := (38.0 + 16.0 * _r(seed_value, 320 + k)) * scale
		var twig: Array = []
		for step in 6:
			twig.append(at + along * twig_len * float(step) / 5.0)
		_band(b, twig, 3.6 * scale, 2.0 * scale, _a(PINE_DARK, fade), _a(PINE_DARK.darkened(0.2), fade))
		var pairs := 7 + floori(_r(seed_value, 330 + k) * 2.0)
		for p in pairs:
			var base := at + along * twig_len * (float(p) + 0.5) / float(pairs)
			for side in [-1.0, 1.0]:
				var dir := along.rotated(side * 0.7)
				var needle_len := (15.0 + 4.0 * _r(seed_value, 340 + k * 10 + p * 2 + (1 if side > 0.0 else 0))) * scale
				var across := dir.orthogonal() * 1.3 * scale
				_tri1(b, base - across, base + across, base + dir * needle_len, _a(col.darkened(0.25) if side < 0.0 else col, fade))
	for k in _count(5, share, scale):
		var at := _keep_clear(_spot(center, falloff, seed_value + 200, k, 0.9), center, 18.0 * scale)
		var fade := lerpf(0.95, 0.4, _edge(at, center, falloff))
		var tilt := 0.5 * (_r(seed_value, 430 + k) - 0.5)
		_oval(b, at + Vector2(0.0, 0.9) * scale, Vector2(11.4, 16.6) * scale, tilt, _a(OUTLINE, 0.55 * fade))
		_oval(b, at, Vector2(9.8, 15.0) * scale, tilt, _a(CONE_BROWN, fade))
		# Three rows of darker scales, every other row offset.
		for row in 3:
			var xs := [-4.6, 0.0, 4.6] if row % 2 == 0 else [-2.3, 2.3]
			for x in xs:
				_oval(b, at + (Vector2(x, -7.5 + 7.5 * row) * scale).rotated(tilt), Vector2(2.8, 2.2) * scale, tilt, _a(CONE_DARK, fade))
		_oval(b, at + (Vector2(-3.6, -6.4) * scale).rotated(tilt), Vector2(3.0, 3.8) * scale, tilt, _a(CONE_BROWN.lightened(0.35), fade))
	for k in _count(46, share, scale):
		var at := _spot(center, falloff, seed_value + 300, k, 1.0)
		var fade := lerpf(0.9, 0.12, _edge(at, center, falloff))
		var dir := Vector2.RIGHT.rotated(TAU * _r(seed_value, 450 + k))
		var needle_len := (13.0 + 5.0 * _r(seed_value, 470 + k)) * scale
		var across := dir.orthogonal() * 1.0 * scale
		_tri1(b, at - dir * needle_len * 0.5 - across, at - dir * needle_len * 0.5 + across, at + dir * needle_len * 0.5, _a(col, fade))


# Drifts of fallen maple leaves in red, orange and gold, with dark outlines, light veins and scraps.
static func _autumn(b: Dictionary, center: Vector2, falloff: Vector2, seed_value: int, col: Color, scale: float, share: float) -> void:
	for k in _count(18, share, scale):
		var at := _keep_clear(_spot(center, falloff, seed_value + 400, k, 0.9), center, 14.0 * scale)
		var edge := _edge(at, center, falloff)
		var fade := lerpf(0.95, 0.4, edge)
		var radius := lerpf(24.0, 13.0, edge) * (0.85 + 0.3 * _r(seed_value, 420 + k)) * scale
		var rot := TAU * _r(seed_value, 440 + k)
		_fan(b, _maple_outline(at + Vector2(0.0, 0.9) * scale, radius * 1.12, rot), _a(OUTLINE, 0.5 * fade))
		var leaf := _maple_outline(at, radius, rot)
		_fan(b, leaf, _a(_leaf_tone(col, k), fade))
		var stem := at + (Vector2(0.0, 0.4) * radius).rotated(rot)
		for tip in MAPLE_TIPS:
			_band(b, [stem, at + (tip * radius).rotated(rot)], 1.1 * scale, 0.4 * scale, _a(MAPLE_VEIN, 0.75 * fade), _a(MAPLE_VEIN, 0.5 * fade))
	for k in _count(28, share, scale):
		var at := _spot(center, falloff, seed_value + 500, k, 1.0)
		var fade := lerpf(0.9, 0.15, _edge(at, center, falloff))
		var size := (3.6 + 2.0 * _r(seed_value, 460 + k)) * scale
		_oval(b, at, Vector2(size, size * 0.55), TAU * _r(seed_value, 480 + k), _a(_leaf_tone(col, k + 1).darkened(0.1), fade))


# Buried slices of old wood: large logs near the middle, small ones further out, grain bands under them.
static func _heartwood(b: Dictionary, center: Vector2, falloff: Vector2, seed_value: int, col: Color, scale: float, share: float) -> void:
	for g in 2:
		var lane := (-0.4 if g == 0 else 0.42) * falloff.y
		var grain: Array = []
		for step in 15:
			var t := float(step) / 14.0
			var x := lerpf(-0.95, 0.95, t) * falloff.x
			var y := lane + sin(t * TAU * 1.5 + float(g) * 2.0) * 9.0 * scale + (t - 0.5) * 0.12 * falloff.y
			grain.append(center + Vector2(x, y))
		_band(b, grain, 12.0 * scale, 12.0 * scale, _a(col.darkened(0.35), 0.5), _a(col.darkened(0.35), 0.5), true)
		_band(b, grain, 3.5 * scale, 3.5 * scale, _a(HEART_DARK, 0.5), _a(HEART_DARK, 0.5), true)
	for k in _count(4, share, scale):
		var radius := (24.0 + 7.0 * _r(seed_value, 500 + k)) * scale
		var at := _keep_clear(_spot(center, falloff, seed_value + 600, k, 1.6), center, radius)
		_log_end(b, at, radius, seed_value + 700 + k * 13, col, scale)
	for k in _count(5, share, scale):
		var radius := (10.0 + 4.0 * _r(seed_value, 520 + k)) * scale
		var at := _keep_clear(_spot(center, falloff, seed_value + 800, k, 0.6), center, radius)
		_log_end(b, at, radius, seed_value + 900 + k * 13, col, scale)


# A log cut across the grain: bark rim, four nested growth rings, a dark heart and one crack.
static func _log_end(b: Dictionary, at: Vector2, radius: float, seed_value: int, col: Color, scale: float) -> void:
	var rim := Vector2(radius, radius * 0.9)
	_blob(b, at + Vector2(0.0, 0.8) * scale, rim + Vector2.ONE * 1.2 * scale, _a(OUTLINE, 0.55), seed_value, 12)
	_blob(b, at, rim, _a(BARK_DARK, 0.97), seed_value + 1, 12)
	_blob(b, at, rim * 0.86, _a(WOOD_LIGHT, 0.95), seed_value + 2, 12)
	for ring in 4:
		var tone := col.darkened(0.15) if ring % 2 == 0 else col.lightened(0.2)
		_blob(b, at, rim * (0.72 - 0.16 * float(ring)), _a(tone, 0.95), seed_value + 3 + ring, 12)
	_blob(b, at, rim * 0.14, _a(HEART_DARK, 1.0), seed_value + 9, 8)
	var crack := Vector2.RIGHT.rotated(TAU * _r(seed_value, 77))
	_band(b, [at + crack * radius * 0.1, at + crack * radius * 0.92], 1.6 * scale, 0.8 * scale, _a(HEART_DARK, 0.9), _a(BARK_DARK, 0.9))


# Four crooked stems wind in from the sides with thorns, and clusters of berries hang off them.
static func _sloe(b: Dictionary, center: Vector2, falloff: Vector2, seed_value: int, col: Color, scale: float, share: float) -> void:
	for k in 4:
		var path: Array = []
		for step in 16:
			path.append(_sloe_stem(center, falloff, seed_value, k, float(step) / 15.0, scale))
		var a0 := lerpf(0.9, 0.5, _edge(path[0], center, falloff))
		var a1 := lerpf(0.9, 0.5, _edge(path[15], center, falloff))
		_band(b, path, 7.0 * scale, 3.5 * scale, _a(THORN_INK, a0), _a(THORN_INK, a1))
		var thorns := 5 + floori(_r(seed_value, 1100 + k) * 3.0)
		for th in thorns:
			var t := (float(th) + 0.5) / float(thorns)
			var at := _sloe_stem(center, falloff, seed_value, k, t, scale)
			var before := _sloe_stem(center, falloff, seed_value, k, maxf(t - 0.02, 0.0), scale)
			var after := _sloe_stem(center, falloff, seed_value, k, minf(t + 0.02, 1.0), scale)
			var forward := (after - before).normalized()
			var out := forward.orthogonal() * (1.0 if th % 2 == 0 else -1.0)
			var thorn_len := (12.0 + 4.0 * _r(seed_value, 1120 + k * 8 + th)) * scale
			var tip := at + (out - forward * 0.5).normalized() * thorn_len
			_tri1(b, at - forward * 3.0 * scale, at + forward * 3.0 * scale, tip, _a(THORN_INK, lerpf(0.9, 0.5, _edge(at, center, falloff))))
	# Clusters of two or three berries on short stalks: 14 in all.
	var clusters := [3, 2, 2, 3, 2, 2]
	for c in clusters.size():
		var on_stem := _sloe_stem(center, falloff, seed_value, c % 4, lerpf(0.3, 0.75, _r(seed_value, 1200 + c)), scale)
		var hang := Vector2(0.0, 1.0 if on_stem.y > center.y else -1.0)
		var cluster := _keep_clear(on_stem + hang * 20.0 * scale, center, 16.0 * scale)
		var members: int = clusters[c]
		for q in members:
			var at := cluster + Vector2((float(q) - float(members - 1) * 0.5) * 19.0, 3.0 * sin(float(q) * 2.1)) * scale
			_band(b, [on_stem, at], 1.0 * scale, 1.0 * scale, _a(THORN_INK, 0.9), _a(THORN_INK, 0.9))
			_berry(b, at, (9.0 + 4.0 * _r(seed_value, 1300 + c * 4 + q)) * scale, col, seed_value + 1400 + c * 11 + q * 3, scale)
	# A few small oval leaves.
	for k in 8:
		var leaf_on := _sloe_stem(center, falloff, seed_value, k % 4, lerpf(0.15, 0.85, _r(seed_value, 1500 + k)), scale)
		var lean := 0.9 if k % 2 == 0 else -0.9
		_oval(b, _keep_clear(leaf_on + Vector2(0.0, -9.0) * scale, center, 10.0 * scale), Vector2(10.0, 4.6) * scale, lean, _a(LEAF_SLOE, 0.95))


# Point along sloe stem k: t runs from the outer end (0) to the inner end (1). Stems sit above
# and below the sign, never across it.
static func _sloe_stem(center: Vector2, falloff: Vector2, seed_value: int, k: int, t: float, scale: float) -> Vector2:
	var side := -1.0 if k % 2 == 0 else 1.0
	var lane := (0.42 + 0.2 * _r(seed_value, 1090 + k)) * (1.0 if k < 2 else -1.0)
	var x := side * lerpf(0.97, 0.1, t) * falloff.x
	var y := lane * falloff.y + sin(t * TAU * 1.25 + float(k) * 1.7) * 14.0 * scale
	return center + Vector2(x, y)


# A round berry: dark outline, dusty pale bloom on the upper left, tiny highlight.
static func _berry(b: Dictionary, at: Vector2, radius: float, col: Color, seed_value: int, scale: float) -> void:
	_blob(b, at + Vector2(0.0, 0.7) * scale, Vector2.ONE * (radius + scale), _a(OUTLINE, 0.6), seed_value, 12)
	_blob(b, at, Vector2.ONE * radius, _a(col.darkened(0.12), 0.97), seed_value + 1, 12)
	_blob(b, at + Vector2(-0.3, -0.35) * radius, Vector2.ONE * radius * 0.5, _a(BERRY_BLOOM, 0.4), seed_value + 2, 10)
	_blob(b, at + Vector2(-0.4, -0.45) * radius, Vector2.ONE * radius * 0.13, Color(1.0, 1.0, 1.0, 0.9), seed_value + 3, 6)


# Fallen birch logs with cut ends, curled bark strips and small leaves on the forest floor.
static func _silver(b: Dictionary, center: Vector2, falloff: Vector2, seed_value: int, col: Color, scale: float, share: float) -> void:
	# Above and below the sign, never behind it.
	var places: Array[Vector2] = [Vector2(-0.34, -0.5), Vector2(0.4, 0.52), Vector2(-0.42, 0.62), Vector2(0.46, -0.6)]
	for k in places.size():
		var log_seed := seed_value + 1600 + k * 97
		var length := (110.0 + 60.0 * _r(log_seed, 1)) * scale
		var thick := (31.0 + 6.0 * _r(log_seed, 2)) * scale
		var at := center + places[k] * falloff + Vector2(_r(log_seed, 3) - 0.5, 0.0) * 40.0 * scale
		var dir := Vector2.RIGHT.rotated(0.7 * (_r(log_seed, 4) - 0.5))
		var fade := lerpf(0.95, 0.7, _edge(at, center, falloff))
		_birch_log(b, at, dir, length, thick, fade, scale, log_seed)
	for k in _count(12, share, scale):
		var radius := (7.0 + 2.0 * _r(seed_value, 1700 + k)) * scale
		var at := _keep_clear(_spot(center, falloff, seed_value + 1100, k, 0.9), center, 12.0 * scale)
		var fade := lerpf(0.95, 0.5, _edge(at, center, falloff))
		var start := TAU * _r(seed_value, 1710 + k)
		var span := 2.3 + 0.5 * _r(seed_value, 1720 + k)
		var outer_arc: Array = []
		var inner_arc: Array = []
		for step in 9:
			var a := start + span * float(step) / 8.0
			outer_arc.append(at + Vector2(cos(a), sin(a)) * radius)
			inner_arc.append(at + Vector2(cos(a), sin(a)) * (radius - 1.6 * scale))
		_band(b, outer_arc, 6.6 * scale, 6.6 * scale, _a(OUTLINE, 0.5 * fade), _a(OUTLINE, 0.5 * fade), true)
		_band(b, outer_arc, 4.6 * scale, 4.6 * scale, _a(BIRCH_CREAM, fade), _a(BIRCH_CREAM, fade), true)
		_band(b, inner_arc, 2.2 * scale, 2.2 * scale, _a(BIRCH_PEACH, fade), _a(BIRCH_PEACH, fade), true)
	for k in _count(18, share, scale):
		var at := _keep_clear(_spot(center, falloff, seed_value + 1300, k, 0.9), center, 8.0 * scale)
		var fade := lerpf(0.95, 0.5, _edge(at, center, falloff))
		var dir := Vector2.RIGHT.rotated(TAU * _r(seed_value, 1730 + k))
		var leaf_size := (9.0 + 4.0 * _r(seed_value, 1740 + k)) * scale
		var tone := LEAF_GREEN if k % 2 == 0 else LEAF_LIME
		_pointed_leaf(b, at, dir, leaf_size * 1.3, _a(OUTLINE, 0.5 * fade))
		_pointed_leaf(b, at, dir, leaf_size, _a(tone, fade))


# One fallen birch log: dark outline, cream bark with a shaded underside, dark cross marks and a cut end with peach rings.
static func _birch_log(b: Dictionary, at: Vector2, dir: Vector2, length: float, thick: float, fade: float, scale: float, seed_value: int) -> void:
	var down := dir.orthogonal()
	if down.y < 0.0:
		down = -down
	var end_a := at - dir * length * 0.5
	var end_b := at + dir * length * 0.5
	_band(b, [end_a, end_b], thick + 5.0 * scale, thick + 5.0 * scale, _a(OUTLINE, 0.9 * fade), _a(OUTLINE, 0.9 * fade))
	_band(b, [end_a, end_b], thick, thick, _a(BIRCH_CREAM, fade), _a(BIRCH_CREAM, fade))
	var under_a := end_a + down * thick * 0.28
	var under_b := end_b + down * thick * 0.28
	_band(b, [under_a, under_b], thick * 0.44, thick * 0.44, _a(BIRCH_SHADE, fade), _a(BIRCH_SHADE, fade))
	var marks := 6 + floori(_r(seed_value, 1630) * 4.0)
	for m in marks:
		var t := lerpf(0.08, 0.78, (float(m) + 0.5) / float(marks))
		var across := down * thick * (0.3 * _r(seed_value, 1640 + m) - 0.12)
		var mark_len := (6.0 + 9.0 * _r(seed_value, 1660 + m)) * scale
		var mid := end_a.lerp(end_b, t) + across
		_band(b, [mid - dir * mark_len * 0.5, mid + dir * mark_len * 0.5], 2.4 * scale, 2.0 * scale, _a(BIRCH_MARK, fade), _a(BIRCH_MARK, fade))
	# Cut end: a disc across the log with two peach rings.
	var cut := end_b + dir * thick * 0.08
	var turn := dir.angle()
	_oval(b, cut, Vector2(thick * 0.36, thick * 0.6), turn, _a(OUTLINE, fade))
	_oval(b, cut, Vector2(thick * 0.3, thick * 0.5), turn, _a(BIRCH_CREAM, fade))
	_oval(b, cut, Vector2(thick * 0.22, thick * 0.36), turn, _a(BIRCH_PEACH, fade))
	_oval(b, cut, Vector2(thick * 0.15, thick * 0.24), turn, _a(BIRCH_CREAM, fade))
	_oval(b, cut, Vector2(thick * 0.08, thick * 0.13), turn, _a(BIRCH_PEACH, fade))


# A small pointed leaf: a diamond along dir, widest at its middle.
static func _pointed_leaf(b: Dictionary, at: Vector2, dir: Vector2, length: float, col: Color) -> void:
	var side := dir.orthogonal() * length * 0.22
	_fan(b, [at + dir * length * 0.5, at + side, at - dir * length * 0.5, at - side], col)


# A beach: soft sand patches, wavy foam lines, scallops, starfish, coconuts and pebbles.
static func _shore(b: Dictionary, center: Vector2, falloff: Vector2, seed_value: int, col: Color, scale: float, share: float) -> void:
	for k in _count(3, share, scale):
		var at := _spot(center, falloff, seed_value + 1400, k, 1.2)
		var radius := (110.0 + 30.0 * _r(seed_value, 1750 + k)) * scale
		# Thin layers on top of each other, so the sand has no hard edge.
		for layer in 5:
			_blob(b, at, Vector2(radius, radius * 0.55) * (1.0 - 0.17 * layer), _a(SAND_LIGHT, 0.07), seed_value + 1410 + k * 5 + layer, 24)
	var lanes := [-0.55, 0.42, 0.8]
	for k in 3:
		var lane: float = float(lanes[k]) * falloff.y
		var wave: Array = []
		for step in 17:
			var t := float(step) / 16.0
			var x := lerpf(-0.92, 0.92, t) * falloff.x
			var y := lane + sin(t * TAU * 1.5 + float(k) * 2.0) * 10.0 * scale
			wave.append(center + Vector2(x, y))
		_band(b, wave, 14.0 * scale, 14.0 * scale, _a(TURQUOISE, 0.9), _a(TURQUOISE, 0.9), true)
		_band(b, wave, 6.0 * scale, 6.0 * scale, _a(FOAM, 0.95), _a(FOAM, 0.95), true)
	for k in _count(22, share, scale):
		var at := _spot(center, falloff, seed_value + 1900, k, 1.0)
		var fade := lerpf(0.9, 0.2, _edge(at, center, falloff))
		var grain := (2.0 + 1.6 * _r(seed_value, 1970 + k)) * scale
		var tone := SAND_DARK if k % 2 == 0 else GREY
		_oval(b, at, Vector2(grain, grain * 0.7), TAU * _r(seed_value, 1990 + k), _a(tone, fade))
	for k in _count(7, share, scale):
		var size := (15.0 + 5.0 * _r(seed_value, 1800 + k)) * scale
		var at := _keep_clear(_spot(center, falloff, seed_value + 1500, k, 0.9), center, size)
		var fade := lerpf(0.95, 0.55, _edge(at, center, falloff))
		var fill := SCALLOP_PINK if k % 2 == 0 else SCALLOP_CREAM
		_scallop(b, at, size, TAU * _r(seed_value, 1810 + k), fill, fade)
	for k in _count(3, share, scale):
		var radius := (17.0 + 3.0 * _r(seed_value, 1850 + k)) * scale
		var at := _keep_clear(_spot(center, falloff, seed_value + 1600, k, 0.8), center, radius)
		var fade := lerpf(0.95, 0.6, _edge(at, center, falloff))
		_starfish(b, at, radius, TAU * _r(seed_value, 1860 + k), fade)
	for k in _count(2, share, scale):
		var radius := (15.0 + 3.0 * _r(seed_value, 1870 + k)) * scale
		var at := _keep_clear(_spot(center, falloff, seed_value + 1700, k, 0.8), center, radius)
		var fade := lerpf(0.95, 0.6, _edge(at, center, falloff))
		_coconut(b, at, radius, fade)


# A scallop shell: a fan of five ribs from a hinge point, with a dark outline.
static func _scallop(b: Dictionary, at: Vector2, size: float, rot: float, col: Color, fade: float) -> void:
	var dir := Vector2.UP.rotated(rot)
	var outer: Array = [at]
	var inner: Array = [at]
	for q in 11:
		var ang := lerpf(-1.0, 1.0, float(q) / 10.0)
		outer.append(at + dir.rotated(ang) * size * 1.14)
		inner.append(at + dir.rotated(ang) * size)
	_fan(b, outer, _a(OUTLINE, 0.9 * fade))
	_fan(b, inner, _a(col, fade))
	for r in range(1, 5):
		var rib := lerpf(-1.0, 1.0, float(r) / 5.0)
		_band(b, [at, at + dir.rotated(rib) * size * 0.95], size * 0.08, size * 0.08, _a(OUTLINE, 0.6 * fade), _a(OUTLINE, 0.6 * fade))


# Tips at radius and notches at 0.42 radius, alternating, for a five-armed star.
static func _star_pts(at: Vector2, radius: float, rot: float) -> Array:
	var pts: Array = []
	for q in 10:
		var reach := radius if q % 2 == 0 else radius * 0.42
		pts.append(at + Vector2.UP.rotated(rot + TAU * float(q) / 10.0) * reach)
	return pts


# A five-armed starfish: dark outline, orange body and light dots on the arms.
static func _starfish(b: Dictionary, at: Vector2, radius: float, rot: float, fade: float) -> void:
	_fan(b, _star_pts(at, radius * 1.16, rot), _a(OUTLINE, 0.9 * fade))
	_fan(b, _star_pts(at, radius, rot), _a(STARFISH, fade))
	for arm in 5:
		var dot := at + Vector2.UP.rotated(rot + TAU * float(arm) / 5.0) * radius * 0.55
		_blob(b, dot, Vector2.ONE * radius * 0.12, _a(FOAM, 0.85 * fade), int(rot * 100.0) + arm, 6)


# A brown coconut with a pale highlight and three dark eyes at one end.
static func _coconut(b: Dictionary, at: Vector2, radius: float, fade: float) -> void:
	var sd := int(at.x) + 3
	_blob(b, at + Vector2(0.0, 0.8) * radius * 0.1, Vector2.ONE * radius * 1.1, _a(OUTLINE, 0.6 * fade), sd, 12)
	_blob(b, at, Vector2.ONE * radius, _a(COCONUT_BROWN, fade), sd + 1, 12)
	_blob(b, at + Vector2(-0.35, -0.35) * radius, Vector2.ONE * radius * 0.3, _a(COCONUT_BROWN.lightened(0.35), 0.6 * fade), sd + 2, 10)
	for eye in [Vector2(-0.28, 0.1), Vector2(0.28, 0.1), Vector2(0.0, 0.4)]:
		_blob(b, at + eye * radius, Vector2.ONE * radius * 0.13, _a(OUTLINE, 0.95 * fade), sd + 3, 6)


# Ancient ginkgo ground: fallen gold fans, old half-buried bronze bells and small golden scraps.
static func _ages(b: Dictionary, center: Vector2, falloff: Vector2, seed_value: int, col: Color, scale: float, share: float) -> void:
	var anchors: Array[Vector2] = [Vector2(-0.6, -0.12), Vector2(0.6, 0.12), Vector2(0.04, 0.68)]
	var tilts := [0.35, -0.3, 0.12]
	for k in 3:
		var at := _keep_clear(center + anchors[k] * falloff, center, 44.0 * scale)
		var height := (30.0 + 14.0 * _r(seed_value, 1950 + k)) * scale
		var fade := lerpf(0.95, 0.7, _edge(at, center, falloff))
		_temple_bell(b, at, height, float(tilts[k]), fade)
	for k in _count(16, share, scale):
		var at := _keep_clear(_spot(center, falloff, seed_value + 2100, k, 0.9), center, 14.0 * scale)
		var edge := _edge(at, center, falloff)
		var fade := lerpf(0.95, 0.4, edge)
		var radius := lerpf(34.0, 20.0, edge) * (0.85 + 0.3 * _r(seed_value, 2110 + k)) * scale
		var rot := TAU * _r(seed_value, 2120 + k)
		_band(b, [at, at + Vector2(0.0, 0.55 * radius).rotated(rot)], 2.0 * scale, 1.2 * scale, _a(VEIN_DARK, fade), _a(VEIN_DARK, fade))
		_fan(b, _ginkgo_outline(at + Vector2(0.0, 1.4) * scale, radius * 1.12, rot), _a(OUTLINE, 0.85 * fade))
		_fan(b, _ginkgo_outline(at, radius, rot), _a(_ginkgo_tone(col, k), fade))
		for v in 7:
			var va := lerpf(-0.85, 0.85, float(v) / 6.0)
			var tip := at + (Vector2(sin(va), -cos(va)) * 0.8 * radius).rotated(rot)
			_band(b, [at, tip], 1.0 * scale, 0.4 * scale, _a(BELL_LIGHT, 0.75 * fade), _a(BELL_LIGHT, 0.5 * fade))
	for k in _count(26, share, scale):
		var at := _spot(center, falloff, seed_value + 2200, k, 1.0)
		var fade := lerpf(0.9, 0.15, _edge(at, center, falloff))
		var scrap := (2.4 + 1.6 * _r(seed_value, 2130 + k)) * scale
		_oval(b, at, Vector2(scrap, scrap * 0.6), TAU * _r(seed_value, 2150 + k), _a(GINKGO_PALE if k % 2 == 0 else GINKGO_DEEP, fade))


# Three golden tones for fallen ginkgo leaves, picked by index.
static func _ginkgo_tone(col: Color, k: int) -> Color:
	if k % 3 == 1:
		return col
	if k % 3 == 2:
		return GINKGO_DEEP
	return GINKGO_PALE


# Outline of a ginkgo fan with its stalk at centre: about 110 degrees wide, wavy edge, notch in the middle.
static func _ginkgo_outline(center: Vector2, radius: float, angle: float) -> Array:
	var pts: Array = [center]
	for q in 13:
		var a := lerpf(-0.96, 0.96, float(q) / 12.0)
		var reach := 1.0 + 0.05 * sin(a * 9.0) - 0.3 * exp(-pow(a / 0.16, 2.0))
		pts.append(center + (Vector2(sin(a), -cos(a)) * reach * radius).rotated(angle))
	return pts


# Points of a temple bell at a position, height and tilt, from BELL_RIGHT mirrored.
static func _bell_pts(at: Vector2, h: float, tilt: float) -> Array:
	var pts: Array = []
	for p in BELL_RIGHT:
		pts.append(at + (p * h).rotated(tilt))
	for q in range(BELL_RIGHT.size() - 1, 0, -1):
		var m := BELL_RIGHT[q]
		pts.append(at + (Vector2(-m.x, m.y) * h).rotated(tilt))
	return pts


# A point on a tilted bell, given in bell-height units from its centre.
static func _bell_at(at: Vector2, h: float, tilt: float, local: Vector2) -> Vector2:
	return at + (local * h).rotated(tilt)


# One old temple bell, tilted and half sunk in soil: dome, straight sides, flared rim, dark band, loop and patina.
static func _temple_bell(b: Dictionary, at: Vector2, h: float, tilt: float, fade: float) -> void:
	_fan(b, _bell_pts(at, h * 1.12, tilt), _a(OUTLINE, 0.9 * fade))
	_fan(b, _bell_pts(at, h, tilt), _a(BRONZE.lerp(BELL_GOLD, 0.35), fade))
	var hi_a := _bell_at(at, h, tilt, Vector2(-0.16, -0.3))
	var hi_b := _bell_at(at, h, tilt, Vector2(-0.18, 0.2))
	_band(b, [hi_a, hi_b], 0.07 * h, 0.07 * h, _a(BELL_LIGHT, 0.85 * fade), _a(BELL_LIGHT, 0.85 * fade))
	var band_a := _bell_at(at, h, tilt, Vector2(-0.3, 0.0))
	var band_b := _bell_at(at, h, tilt, Vector2(0.3, 0.0))
	_band(b, [band_a, band_b], 0.08 * h, 0.08 * h, _a(BRONZE.darkened(0.55), fade), _a(BRONZE.darkened(0.55), fade))
	var rim_a := _bell_at(at, h, tilt, Vector2(-0.42, 0.42))
	var rim_b := _bell_at(at, h, tilt, Vector2(0.42, 0.42))
	_band(b, [rim_a, rim_b], 0.06 * h, 0.06 * h, _a(BRONZE.darkened(0.5), fade), _a(BRONZE.darkened(0.5), fade))
	_blob(b, _bell_at(at, h, tilt, Vector2(0.2, 0.16)), Vector2.ONE * 0.1 * h, _a(PATINA, 0.55 * fade), int(at.x) + 5, 10)
	_blob(b, _bell_at(at, h, tilt, Vector2(-0.1, 0.32)), Vector2(0.07, 0.05) * h, _a(PATINA, 0.5 * fade), int(at.x) + 6, 8)
	var loop: Array = []
	for q in 9:
		var la := TAU * float(q) / 8.0
		loop.append(_bell_at(at, h, tilt, Vector2(0.0, -0.56) + Vector2(cos(la), sin(la)) * 0.12))
	_band(b, loop, 0.06 * h, 0.06 * h, _a(BELL_GOLD, fade), _a(BELL_GOLD, fade))
	# Soil over the lower rim makes the bell look half-buried.
	_blob(b, _bell_at(at, h, tilt, Vector2(0.0, 0.46)), Vector2(0.56 * h, 0.12 * h), _a(GREY_DEEP, 0.85 * fade), int(at.y) + 9, 12)


# ---------------------------------------------------------------- motes

static func motes(canvas: CanvasItem, center: Vector2, falloff: Vector2, stats: Array, colors: Array, seed_value: int, time: float) -> void:
	var n := mini(stats.size(), colors.size())
	if n == 0:
		return
	var scale := _scale(falloff)
	var share := 1.0 / float(n)
	for m in MOTE_COUNT:
		var i := m % n
		var j := floori(float(m) / float(n))
		var seed_i := _stat_seed(seed_value, i)
		var col := _col(colors, i)
		match String(stats[i]):
			"DAMAGE":
				_ember_mote(canvas, center, falloff, seed_i, j, scale, time)
			"MOVEMENT":
				_droplet_mote(canvas, center, falloff, seed_i, j, scale, time, share)
			"ATTACK SPEED":
				_glint_mote(canvas, center, falloff, seed_i, j, scale, time)
			"HEALTH":
				_spore_mote(canvas, center, falloff, seed_i, j, scale, time, col)
			"EVASION":
				_wisp_mote(canvas, center, falloff, seed_i, j, scale, time, col)
			"MOMENTUM":
				_stone_mote(canvas, center, falloff, j, scale, time, col)
			"BLOSSOM":
				_petal_mote(canvas, center, falloff, seed_i, j, scale, time, col)
			"SAP":
				_sap_mote(canvas, center, falloff, seed_i, j, scale, time, col)
			"NEEDLES":
				_needle_mote(canvas, center, falloff, seed_i, j, scale, time, col)
			"AUTUMN":
				_leaf_mote(canvas, center, falloff, seed_i, j, scale, time, col)
			"HEARTWOOD":
				_ring_mote(canvas, center, falloff, seed_i, j, scale, time, col)
			"SLOE":
				_berry_mote(canvas, center, falloff, seed_i, j, scale, time, col)
			"SILVER":
				_curl_mote(canvas, center, falloff, seed_i, j, scale, time, col)
			"SHORE":
				_shell_mote(canvas, center, falloff, seed_i, j, scale, time, col)
			"AGES":
				_fan_mote(canvas, center, falloff, seed_i, j, scale, time, col)


static func _ember_mote(canvas: CanvasItem, center: Vector2, falloff: Vector2, seed_i: int, j: int, scale: float, time: float) -> void:
	var base := _spot(center, falloff, seed_i + 11, 40 + j, 1.2)
	var life := fposmod(time * 0.11 + float(j) * 0.173, 1.0)
	var fade := sin(PI * life)
	var p := base + Vector2(sin(time * 0.9 + float(j) * 1.7) * 3.0, -life * 36.0) * scale
	canvas.draw_circle(p, 5.0 * scale, Color(1.0, 0.55, 0.3, 0.16 * fade))
	canvas.draw_circle(p, 1.6 * scale, Color(1.0, 0.82, 0.5, 0.9 * fade))


static func _droplet_mote(canvas: CanvasItem, center: Vector2, falloff: Vector2, seed_i: int, j: int, scale: float, time: float, share: float) -> void:
	var streams := _count(9, share, scale)
	var path := _stream(center, falloff, seed_i, (j * 2 + 1) % streams, streams)
	var t := fposmod(time * 0.16 + float(j) * 0.31, 1.0)
	var at := t * float(path.size() - 1)
	var k0 := floori(at)
	var k1 := mini(k0 + 1, path.size() - 1)
	var pa: Vector2 = path[k0]
	var pb: Vector2 = path[k1]
	var p := pa.lerp(pb, at - float(k0))
	var fade := sin(PI * t)
	canvas.draw_circle(p, 4.5 * scale, Color(0.6, 0.85, 1.0, 0.16 * fade))
	canvas.draw_circle(p, 2.0 * scale, Color(0.85, 0.96, 1.0, 0.85 * fade))


static func _glint_mote(canvas: CanvasItem, center: Vector2, falloff: Vector2, seed_i: int, j: int, scale: float, time: float) -> void:
	var base := _spot(center, falloff, seed_i + 19, 50 + j, 1.2)
	var blink := pow(maxf(0.0, sin(time * 7.0 + float(j) * 2.3)), 6.0)
	if blink < 0.02:
		return
	var s := 6.0 * scale * blink
	var c := Color(1.0, 0.96, 0.75, 0.9 * blink)
	canvas.draw_line(base - Vector2(s, 0.0), base + Vector2(s, 0.0), c, 1.2)
	canvas.draw_line(base - Vector2(0.0, s), base + Vector2(0.0, s), c, 1.2)
	canvas.draw_circle(base, 1.3 * scale, Color(1.0, 1.0, 1.0, blink))


static func _spore_mote(canvas: CanvasItem, center: Vector2, falloff: Vector2, seed_i: int, j: int, scale: float, time: float, col: Color) -> void:
	var base := _spot(center, falloff, seed_i + 61, 70 + j, 1.2)
	var p := base + Vector2(sin(time * 0.5 + float(j) * 2.1) * 4.0, sin(time * 0.31 + float(j) * 1.3) * 5.0 - 3.0) * scale
	canvas.draw_circle(p, 4.0 * scale, Color(col.r, col.g, col.b, 0.14))
	canvas.draw_circle(p, 1.6 * scale, Color(0.9, 0.97, 0.8, 0.75))


static func _wisp_mote(canvas: CanvasItem, center: Vector2, falloff: Vector2, seed_i: int, j: int, scale: float, time: float, col: Color) -> void:
	var base := _spot(center, falloff, seed_i + 29, 60 + j, 1.2)
	var fade := pow(sin(PI * fposmod(time * 0.09 + float(j) * 0.13, 1.0)), 2.0)
	var p := base + Vector2(sin(time * 0.35 + float(j) * 2.0) * 9.0, cos(time * 0.27 + float(j)) * 5.0) * scale
	canvas.draw_circle(p, 7.0 * scale, Color(col.r, col.g, col.b, 0.12 * fade))
	canvas.draw_circle(p, 2.2 * scale, Color(col.r, col.g, col.b, 0.55 * fade))


# Stones drift round the same arc band that the ground art draws.
static func _stone_mote(canvas: CanvasItem, center: Vector2, falloff: Vector2, j: int, scale: float, time: float, col: Color) -> void:
	var a := time * 0.22 + float(j) * 2.1
	var rr := 0.5 + 0.12 * sin(time * 0.2 + float(j))
	var p := center + Vector2(cos(a) * falloff.x, sin(a) * falloff.y) * rr
	canvas.draw_circle(p, 3.6 * scale, Color(OUTLINE.r, OUTLINE.g, OUTLINE.b, 0.55))
	canvas.draw_circle(p, 2.5 * scale, Color(col.r, col.g, col.b, 0.85))
	canvas.draw_circle(p + Vector2(-0.8, -0.9) * scale, 1.0 * scale, Color(1.0, 0.95, 1.0, 0.5))


# A petal that drifts down and sideways, narrowing as it turns, and fades in and out.
static func _petal_mote(canvas: CanvasItem, center: Vector2, falloff: Vector2, seed_i: int, j: int, scale: float, time: float, col: Color) -> void:
	var base := _spot(center, falloff, seed_i + 83, 80 + j, 1.2)
	var phase := fposmod(time * 0.05 + float(j) * 0.21, 1.0)
	var p := base + Vector2(sin(phase * TAU) * 7.0, phase * 14.0 - 7.0) * scale
	var fade := pow(sin(PI * phase), 2.0)
	# Edge-on petals look thin; flat-on petals look full.
	var squash := 0.35 + 0.65 * absf(cos(time * 1.1 + float(j) * 1.7))
	var pts := PackedVector2Array()
	for q in 10:
		var a := TAU * float(q) / 10.0
		pts.append(p + Vector2(cos(a) * 3.6 * squash, sin(a) * 2.2) * scale)
	canvas.draw_colored_polygon(pts, _a(col.darkened(0.15), 0.8 * fade))
	canvas.draw_circle(p + Vector2(0.0, -0.8) * scale, 0.9 * scale, _a(col.lightened(0.4), 0.6 * fade))


# A drop that swells, slides slowly down and fades, with a glint on its upper left.
static func _sap_mote(canvas: CanvasItem, center: Vector2, falloff: Vector2, seed_i: int, j: int, scale: float, time: float, col: Color) -> void:
	var base := _spot(center, falloff, seed_i + 97, 90 + j, 1.2)
	var phase := fposmod(time * 0.06 + float(j) * 0.23, 1.0)
	var p := base + Vector2(0.0, phase * 10.0) * scale
	var size := lerpf(1.4, 2.9, phase) * scale
	var fade := sin(PI * phase)
	canvas.draw_circle(p, size + 0.9 * scale, _a(SAP_DARK, 0.5 * fade))
	canvas.draw_circle(p, size, _a(col, 0.9 * fade))
	canvas.draw_circle(p + Vector2(-0.4, -0.4) * size, 0.45 * size, Color(1.0, 0.97, 0.88, 0.85 * fade))


# A thin pine needle that drifts down while slowly turning.
static func _needle_mote(canvas: CanvasItem, center: Vector2, falloff: Vector2, seed_i: int, j: int, scale: float, time: float, col: Color) -> void:
	var base := _spot(center, falloff, seed_i + 105, 110 + j, 1.0)
	var phase := fposmod(time * 0.05 + float(j) * 0.19, 1.0)
	var p := base + Vector2(sin(phase * TAU * 1.5 + float(j)) * 4.0, phase * 16.0 - 8.0) * scale
	var half := Vector2.RIGHT.rotated(time * 0.6 + float(j) * 1.3) * 5.0 * scale
	var fade := sin(PI * phase)
	canvas.draw_line(p - half, p + half, _a(OUTLINE, 0.35 * fade), 2.4 * scale)
	canvas.draw_line(p - half, p + half, _a(col, 0.9 * fade), 1.2 * scale)


# A small maple leaf that rocks from side to side as it falls.
static func _leaf_mote(canvas: CanvasItem, center: Vector2, falloff: Vector2, seed_i: int, j: int, scale: float, time: float, col: Color) -> void:
	var base := _spot(center, falloff, seed_i + 117, 120 + j, 1.2)
	var phase := fposmod(time * 0.045 + float(j) * 0.27, 1.0)
	var sway := sin(time * 1.4 + float(j) * 2.1)
	var p := base + Vector2(sway * 6.0, phase * 14.0 - 7.0) * scale
	var fade := sin(PI * phase)
	var radius := 5.4 * scale
	canvas.draw_colored_polygon(PackedVector2Array(_maple_outline(p + Vector2(0.0, 0.6) * scale, radius * 1.12, 0.7 * sway)), _a(OUTLINE, 0.4 * fade))
	canvas.draw_colored_polygon(PackedVector2Array(_maple_outline(p, radius, 0.7 * sway)), _a(_leaf_tone(col, j), 0.9 * fade))


# A thin growth ring that slowly widens and fades.
static func _ring_mote(canvas: CanvasItem, center: Vector2, falloff: Vector2, seed_i: int, j: int, scale: float, time: float, col: Color) -> void:
	var base := _spot(center, falloff, seed_i + 131, 130 + j, 1.0)
	var phase := fposmod(time * 0.06 + float(j) * 0.31, 1.0)
	var radius := lerpf(2.0, 9.0, phase) * scale
	canvas.draw_arc(base, radius, 0.0, TAU, 28, _a(col.lightened(0.2), 0.8 * (1.0 - phase)), 1.4 * scale)


# A tiny glint on a berry that swells and fades.
static func _berry_mote(canvas: CanvasItem, center: Vector2, falloff: Vector2, seed_i: int, j: int, scale: float, time: float, col: Color) -> void:
	var base := _spot(center, falloff, seed_i + 143, 140 + j, 1.2)
	var phase := fposmod(time * 0.07 + float(j) * 0.19, 1.0)
	var fade := sin(PI * phase)
	var size := lerpf(1.0, 2.8, phase) * scale
	canvas.draw_circle(base, size + 0.9 * scale, _a(OUTLINE, 0.4 * fade))
	canvas.draw_circle(base, size, _a(col.lightened(0.15), 0.9 * fade))
	canvas.draw_circle(base + Vector2(-0.4, -0.4) * size, 0.4 * size, Color(1.0, 1.0, 1.0, 0.85 * fade))


# A small white bark curl that drifts down slowly and turns as it goes.
static func _curl_mote(canvas: CanvasItem, center: Vector2, falloff: Vector2, seed_i: int, j: int, scale: float, time: float, col: Color) -> void:
	var base := _spot(center, falloff, seed_i + 161, 160 + j, 1.2)
	var phase := fposmod(time * 0.035 + float(j) * 0.29, 1.0)
	var p := base + Vector2(sin(phase * TAU) * 4.0, phase * 14.0 - 7.0) * scale
	var fade := sin(PI * phase)
	var radius := 3.4 * scale
	var turn := time * 0.9 + float(j) * 1.7
	canvas.draw_arc(p, radius, turn, turn + 4.0, 12, _a(col.darkened(0.45), 0.4 * fade), 3.0 * scale)
	canvas.draw_arc(p, radius, turn, turn + 4.0, 12, _a(BIRCH_CREAM, 0.95 * fade), 1.6 * scale)
	canvas.draw_arc(p, radius * 0.7, turn, turn + 3.2, 8, _a(BIRCH_PEACH, 0.9 * fade), 1.0 * scale)


# A small pale bubble that rises slowly and wobbles, with a highlight.
static func _shell_mote(canvas: CanvasItem, center: Vector2, falloff: Vector2, seed_i: int, j: int, scale: float, time: float, col: Color) -> void:
	var base := _spot(center, falloff, seed_i + 171, 170 + j, 1.2)
	var phase := fposmod(time * 0.05 + float(j) * 0.21, 1.0)
	var p := base + Vector2(sin(time * 1.6 + float(j) * 2.0) * 2.5, 8.0 - phase * 16.0) * scale
	var fade := sin(PI * phase)
	var radius := lerpf(2.2, 3.4, phase) * scale
	canvas.draw_arc(p, radius + 0.6 * scale, 0.0, TAU, 16, _a(col.darkened(0.3), 0.4 * fade), 1.0 * scale)
	canvas.draw_arc(p, radius, 0.0, TAU, 16, _a(FOAM, 0.9 * fade), 1.2 * scale)
	canvas.draw_circle(p + Vector2(-0.4, -0.4) * radius, 0.35 * radius, Color(1.0, 1.0, 1.0, 0.85 * fade))


# A tiny ginkgo leaf that sinks and swings from side to side.
static func _fan_mote(canvas: CanvasItem, center: Vector2, falloff: Vector2, seed_i: int, j: int, scale: float, time: float, col: Color) -> void:
	var base := _spot(center, falloff, seed_i + 151, 150 + j, 1.2)
	var phase := fposmod(time * 0.04 + float(j) * 0.25, 1.0)
	var sway := sin(time * 1.2 + float(j) * 2.3)
	var p := base + Vector2(sway * 5.0, phase * 14.0 - 7.0) * scale
	var fade := sin(PI * phase)
	var radius := 4.8 * scale
	var rot := 0.6 * sway
	canvas.draw_colored_polygon(PackedVector2Array(_ginkgo_outline(p + Vector2(0.0, 0.6) * scale, radius * 1.14, rot)), _a(OUTLINE, 0.4 * fade))
	canvas.draw_colored_polygon(PackedVector2Array(_ginkgo_outline(p, radius, rot)), _a(_ginkgo_tone(col, j), 0.9 * fade))


# ---------------------------------------------------------------- icons

static func icon(canvas: CanvasItem, center: Vector2, size: float, stat: String, color: Color) -> void:
	var s := size * 0.5
	match stat:
		"DAMAGE":
			_shape(canvas, _pts(center, s, [Vector2(0, -1), Vector2(0.6, -0.1), Vector2(0.3, 1), Vector2(-0.35, 0.9), Vector2(-0.6, -0.2)]), color.darkened(0.1))
			canvas.draw_colored_polygon(_pts(center, s, [Vector2(0, -1), Vector2(0.6, -0.1), Vector2(0, 0.2)]), color.lightened(0.35))
		"MOVEMENT":
			var outer := RootArt.curve(Vector2(-1, 0.75), Vector2(-0.7, -0.9), Vector2(1, -0.8), 6)
			var inner := RootArt.curve(Vector2(1, -0.8), Vector2(0.7, 0.9), Vector2(-1, 0.75), 6)
			var wing := PackedVector2Array()
			for p in outer:
				wing.append(center + p * s)
			for i in range(1, inner.size() - 1):
				wing.append(center + inner[i] * s)
			_shape(canvas, wing, color)
		"ATTACK SPEED":
			_shape(canvas, _pts(center, s, [Vector2(0.35, -1), Vector2(-0.75, 0.25), Vector2(-0.05, 0.25), Vector2(-0.35, 1), Vector2(0.75, -0.3), Vector2(0.05, -0.3)]), color)
		"HEALTH":
			canvas.draw_colored_polygon(PackedVector2Array(_heart_points(center, size / 29.0, 0.0)), color)
			canvas.draw_polyline(_closed(PackedVector2Array(_heart_points(center, size / 29.0, 0.0))), OUTLINE, 1.2)
		"EVASION":
			var left := RootArt.curve(Vector2(0, 1), Vector2(-0.8, 0.0), Vector2(0, -1), 6)
			var right := RootArt.curve(Vector2(0, -1), Vector2(0.8, 0.0), Vector2(0, 1), 6)
			var feather := PackedVector2Array()
			for p in left:
				feather.append(center + p * s)
			for i in range(1, right.size() - 1):
				feather.append(center + right[i] * s)
			_shape(canvas, feather, color)
			canvas.draw_line(center + Vector2(0, 0.9) * s, center + Vector2(0, -0.9) * s, OUTLINE, 1.0)
		"MOMENTUM":
			var spiral := PackedVector2Array()
			for q in 16:
				var t := float(q) / 15.0
				var ang := t * TAU * 1.4
				spiral.append(center + Vector2(cos(ang), sin(ang)) * (0.15 + 0.8 * t) * s)
			canvas.draw_polyline(spiral, OUTLINE, 3.0)
			canvas.draw_polyline(spiral, color, 1.6)
		"BLOSSOM":
			# Five rounded petals with a dark outline each, then a gold centre.
			for petal in 5:
				var dir := Vector2.UP.rotated(TAU * float(petal) / 5.0)
				var outline_pts := PackedVector2Array()
				for q in 10:
					var a := TAU * float(q) / 10.0
					outline_pts.append(center + dir * (0.5 * s + sin(a) * 0.5 * s) + dir.orthogonal() * cos(a) * 0.42 * s)
				_shape(canvas, outline_pts, color)
			canvas.draw_circle(center, 0.36 * s, OUTLINE)
			canvas.draw_circle(center, 0.26 * s, BLOSSOM_GOLD)
		"SAP":
			# A teardrop with a dark outline and a highlight on the upper left.
			var drop := _pts(center, s, [Vector2(0, -1), Vector2(0.34, -0.3), Vector2(0.62, 0.15), Vector2(0.6, 0.5), Vector2(0.32, 0.86), Vector2(0, 0.95), Vector2(-0.32, 0.86), Vector2(-0.6, 0.5), Vector2(-0.62, 0.15), Vector2(-0.34, -0.3)])
			_shape(canvas, drop, color.darkened(0.08))
			canvas.draw_circle(center + Vector2(-0.3, 0.25) * s, 0.22 * s, Color(1.0, 0.97, 0.88, 0.9))
		"NEEDLES":
			# A fan of five needles from one point at the bottom.
			var fan_base := center + Vector2(0.0, 0.8) * s
			for q in 5:
				canvas.draw_line(fan_base, fan_base + Vector2.UP.rotated((float(q) - 2.0) * 0.36) * 1.5 * s, OUTLINE, 3.2)
			for q in 5:
				canvas.draw_line(fan_base, fan_base + Vector2.UP.rotated((float(q) - 2.0) * 0.36) * 1.5 * s, color, 1.8)
		"AUTUMN":
			# A maple leaf with a dark outline and light veins.
			var maple_pts := _maple_outline(center, s * 0.9, 0.0)
			_shape(canvas, PackedVector2Array(_maple_outline(center + Vector2(0.0, 0.1) * s, s * 1.08, 0.0)), OUTLINE)
			_shape(canvas, PackedVector2Array(maple_pts), color)
			for tip in MAPLE_TIPS:
				canvas.draw_line(center + Vector2(0.0, 0.35) * s, center + tip * s * 0.9, MAPLE_VEIN, 1.0)
		"HEARTWOOD":
			# A log end: dark bark rim, two growth rings and a dark heart.
			canvas.draw_circle(center, s, BARK_DARK)
			canvas.draw_circle(center, s * 0.84, WOOD_LIGHT)
			canvas.draw_arc(center, s * 0.6, 0.0, TAU, 28, color.darkened(0.15), 2.0)
			canvas.draw_arc(center, s * 0.34, 0.0, TAU, 22, color.darkened(0.15), 1.6)
			canvas.draw_circle(center, s * 0.14, HEART_DARK)
		"SLOE":
			# Two berries on a forked stalk, with one leaf.
			var sloe_fork := center + Vector2(0.0, -0.05) * s
			canvas.draw_line(center + Vector2(0.0, -0.9) * s, sloe_fork, THORN_INK, 2.0)
			for sloe_berry in [center + Vector2(-0.42, 0.5) * s, center + Vector2(0.42, 0.45) * s]:
				canvas.draw_line(sloe_fork, sloe_berry, THORN_INK, 1.6)
				canvas.draw_circle(sloe_berry, 0.42 * s, OUTLINE)
				canvas.draw_circle(sloe_berry, 0.36 * s, color.darkened(0.12))
				canvas.draw_circle(sloe_berry + Vector2(-0.14, -0.16) * s, 0.14 * s, Color(BERRY_BLOOM, 0.5))
				canvas.draw_circle(sloe_berry + Vector2(-0.16, -0.22) * s, 0.05 * s, Color(1.0, 1.0, 1.0, 0.9))
			var sloe_leaf: Array = []
			for q in 10:
				var a := TAU * float(q) / 10.0
				sloe_leaf.append(center + Vector2(0.45, -0.6) * s + Vector2(cos(a) * 0.42 * s, sin(a) * 0.2 * s).rotated(-0.7))
			_shape(canvas, PackedVector2Array(sloe_leaf), LEAF_SLOE)
		"SILVER":
			# A short white birch log with dark marks and a pale cut end.
			var log_a := center + Vector2(-0.9, 0.25) * s
			var log_b := center + Vector2(0.9, -0.25) * s
			var log_dir := (log_b - log_a).normalized()
			canvas.draw_line(log_a, log_b, OUTLINE, 4.2)
			canvas.draw_line(log_a, log_b, BIRCH_CREAM, 2.6)
			canvas.draw_circle(log_b, 0.46 * s, OUTLINE)
			canvas.draw_circle(log_b, 0.38 * s, BIRCH_CREAM)
			canvas.draw_arc(log_b, 0.2 * s, 0.0, TAU, 14, BIRCH_PEACH, 1.2)
			for mark in [0.2, 0.42, 0.62]:
				var mark_at: Vector2 = log_a.lerp(log_b, mark)
				canvas.draw_line(mark_at - log_dir * 0.1 * s, mark_at + log_dir * 0.1 * s, BIRCH_MARK, 1.2)
		"SHORE":
			# A scallop shell: a fan of five ribs with a dark outline.
			var shell_hinge := center + Vector2(0.0, 0.75) * s
			var shell_out: Array = [shell_hinge]
			var shell_in: Array = [shell_hinge]
			for q in 9:
				var shell_ang := lerpf(-1.0, 1.0, float(q) / 8.0)
				var shell_dir := Vector2(sin(shell_ang), -cos(shell_ang))
				shell_out.append(shell_hinge + shell_dir * 0.98 * s)
				shell_in.append(shell_hinge + shell_dir * 0.86 * s)
			_shape(canvas, PackedVector2Array(shell_out), OUTLINE)
			_shape(canvas, PackedVector2Array(shell_in), SCALLOP_PINK)
			for r in range(1, 5):
				var rib_ang := lerpf(-1.0, 1.0, float(r) / 5.0)
				canvas.draw_line(shell_hinge, shell_hinge + Vector2(sin(rib_ang), -cos(rib_ang)) * 0.86 * s, OUTLINE, 1.0)
		"AGES":
			# A ginkgo fan with a stalk, light veins and a dark outline.
			var fan_at := center + Vector2(0.0, 0.8) * s
			_shape(canvas, PackedVector2Array(_ginkgo_outline(fan_at, 1.02 * s, 0.0)), OUTLINE)
			_shape(canvas, PackedVector2Array(_ginkgo_outline(fan_at, 0.9 * s, 0.0)), color)
			canvas.draw_line(fan_at, fan_at + Vector2(0.0, 0.5) * s, VEIN_DARK, 1.6)
			for v in 5:
				var vein_ang := lerpf(-0.8, 0.8, float(v) / 4.0)
				canvas.draw_line(fan_at, fan_at + Vector2(sin(vein_ang), -cos(vein_ang)) * 0.72 * s, BELL_LIGHT, 1.0)
		_:
			canvas.draw_circle(center, s, color)


# Small sign: a dark plaque with a wooden rim, sized to its text.
static func label(canvas: CanvasItem, center: Vector2, title: String, value: String, note: String, stats: Array, colors: Array, locked: bool) -> void:
	var font := ThemeDB.fallback_font
	var icon_count := 1 if locked else mini(stats.size(), 2)
	var text_left := 14.0 + 22.0 * float(icon_count) + 4.0
	var title_w := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var value_w := 0.0 if value.is_empty() else font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var note_w := font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	var top_w := title_w + (value_w + 8.0 if value_w > 0.0 else 0.0)
	var w := clampf(maxf(top_w, note_w) + text_left + 14.0, 150.0, 290.0)
	var h := 40.0
	var rect := Rect2(center - Vector2(w, h) * 0.5, Vector2(w, h))

	var rim := GREY_DEEP if locked else RootArt.BARK
	var title_col := GREY if locked else _col(colors, 0)
	var value_col := GREY_TEXT if locked else CREAM
	var note_col := GREY_NOTE if locked else _a(CREAM, 0.62)
	canvas.draw_colored_polygon(_rounded(rect.grow(2.0), 9.0), rim)
	canvas.draw_colored_polygon(_rounded(rect, 8.0), _a(PLAQUE, 0.85))

	if locked:
		_padlock(canvas, Vector2(rect.position.x + 22.0, center.y), 16.0)
	else:
		for i in icon_count:
			icon(canvas, Vector2(rect.position.x + 23.0 + 22.0 * float(i), center.y), 21.0, String(stats[i]), _col(colors, i).lightened(0.12))

	var x := rect.position.x + text_left
	canvas.draw_string(font, Vector2(x, rect.position.y + 17.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, title_col)
	if value_w > 0.0:
		canvas.draw_string(font, Vector2(x + title_w + 8.0, rect.position.y + 17.0), value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, value_col)
	canvas.draw_string(font, Vector2(x, rect.position.y + 33.0), note, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 10, note_col)


static func _padlock(canvas: CanvasItem, center: Vector2, size: float) -> void:
	var s := size * 0.4
	canvas.draw_rect(Rect2(center + Vector2(-s * 0.7, -s * 0.1), Vector2(s * 1.4, s * 1.0)), GREY)
	canvas.draw_rect(Rect2(center + Vector2(-s * 0.7, -s * 0.1), Vector2(s * 1.4, s * 1.0)), OUTLINE, false, 1.0)
	canvas.draw_arc(center + Vector2(0.0, -s * 0.1), s * 0.5, PI, TAU, 10, GREY, 2.0)


# ---------------------------------------------------------------- shared helpers

static func _shape(canvas: CanvasItem, pts: PackedVector2Array, fill: Color) -> void:
	canvas.draw_colored_polygon(pts, fill)
	canvas.draw_polyline(_closed(pts), OUTLINE, 1.2)


static func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	out.append(pts[0])
	return out


static func _pts(center: Vector2, s: float, unit: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for u in unit:
		out.append(center + (u as Vector2) * s)
	return out


static func _heart_points(p: Vector2, unit: float, ang: float) -> Array:
	var out: Array = []
	for i in 16:
		var t := TAU * float(i) / 16.0
		var sx := sin(t)
		var x := 16.0 * sx * sx * sx
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		out.append(p + Vector2(x, y).rotated(ang) * unit)
	return out


static func _lane_height(k: int, lanes: int) -> float:
	return lerpf(-0.84, 0.84, (float(k) + 0.5) / float(lanes))


# One current, winding from left to right. Droplets ride along the same line.
static func _stream(center: Vector2, falloff: Vector2, seed_value: int, k: int, lanes: int) -> Array:
	var height := _lane_height(k, lanes)
	var reach := sqrt(1.0 - height * height) * 0.94
	var from := -reach * (1.0 - 0.35 * _r(seed_value, 100 + k))
	var to := reach * (1.0 - 0.35 * _r(seed_value, 110 + k))
	var path: Array = []
	for step in 15:
		var x := lerpf(from, to, float(step) / 14.0)
		var y := height + 0.055 * sin(x * 6.0 + k * 1.1) + 0.02 * RootArt.noise(seed_value, 120 + k * 15 + step)
		path.append(center + Vector2(x * falloff.x, y * falloff.y))
	return path


static func _rounded(rect: Rect2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var centres := [
		Vector2(rect.end.x - r, rect.position.y + r),
		Vector2(rect.end.x - r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.position.y + r),
	]
	for c in 4:
		var cen: Vector2 = centres[c]
		var start := -PI * 0.5 + PI * 0.5 * float(c)
		for q in 4:
			var a := start + PI * 0.5 * float(q) / 3.0
			pts.append(cen + Vector2(cos(a), sin(a)) * r)
	return pts


static func _scale(falloff: Vector2) -> float:
	return sqrt(falloff.x * falloff.y / 50600.0)


static func _count(base: int, share: float, scale: float) -> int:
	return maxi(1, roundi(float(base) * share * scale * scale))


static func _stat_seed(seed_value: int, i: int) -> int:
	return seed_value + i * 7919


static func _col(colors: Array, i: int) -> Color:
	if colors.is_empty():
		return CREAM
	return colors[mini(i, colors.size() - 1)] as Color


static func _mix(colors: Array, n: int) -> Color:
	var total := Color(0.0, 0.0, 0.0, 0.0)
	for i in n:
		total += _col(colors, i)
	return total * (1.0 / float(n))


static func _r(seed_value: int, index: int) -> float:
	return (RootArt.noise(seed_value, index) + 1.0) * 0.5


# A point inside the ellipse, biased toward the centre; pushed out of the sign's footprint.
static func _spot(center: Vector2, falloff: Vector2, seed_value: int, i: int, bias: float) -> Vector2:
	var a := TAU * _r(seed_value, i * 4)
	var u := pow(_r(seed_value, i * 4 + 1), bias) * 0.94
	return _free(center + Vector2(cos(a) * falloff.x, sin(a) * falloff.y) * u, center)


static func _free(p: Vector2, center: Vector2) -> Vector2:
	var dx := p.x - center.x
	var dy := p.y - center.y
	if absf(dx) >= CALM_HALF.x or absf(dy) >= CALM_HALF.y:
		return p
	var side := 1.0 if dy >= 0.0 else -1.0
	return Vector2(p.x, center.y + side * (CALM_HALF.y + 6.0 + 0.1 * absf(dx)))


# Batch of triangles: positions, vertex colours and indices, flushed once per zone.
static func _batch() -> Dictionary:
	return {"p": [], "c": [], "i": []}


static func _flush(canvas: CanvasItem, b: Dictionary) -> void:
	if b["i"].is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), PackedInt32Array(b["i"]), PackedVector2Array(b["p"]), PackedColorArray(b["c"]))


static func _add_vertex(b: Dictionary, p: Vector2, c: Color) -> void:
	b["p"].append(p)
	b["c"].append(c)


static func _tri_index(b: Dictionary, i0: int, i1: int, i2: int) -> void:
	b["i"].append(i0)
	b["i"].append(i1)
	b["i"].append(i2)


static func _tri(b: Dictionary, pa: Vector2, pb: Vector2, pc: Vector2, ca: Color, cb: Color, cc: Color) -> void:
	var i0: int = b["p"].size()
	_add_vertex(b, pa, ca)
	_add_vertex(b, pb, cb)
	_add_vertex(b, pc, cc)
	_tri_index(b, i0, i0 + 1, i0 + 2)


static func _tri1(b: Dictionary, pa: Vector2, pb: Vector2, pc: Vector2, col: Color) -> void:
	_tri(b, pa, pb, pc, col, col, col)


static func _fan(b: Dictionary, pts: Array, col: Color) -> void:
	var c := Vector2.ZERO
	for p in pts:
		c += p
	c *= 1.0 / float(pts.size())
	var n := pts.size()
	for j in n:
		_tri1(b, c, pts[j], pts[(j + 1) % n], col)


# Emits a jittered filled ellipse straight into the batch (cheaper than building a point array).
static func _blob(b: Dictionary, p: Vector2, radii: Vector2, col: Color, seed_value: int, steps: int) -> void:
	var c0: int = b["p"].size()
	_add_vertex(b, p, col)
	for j in steps:
		var a := TAU * float(j) / float(steps)
		var jitter := 1.0 + 0.18 * RootArt.noise(seed_value, j)
		_add_vertex(b, p + Vector2(cos(a) * radii.x, sin(a) * radii.y) * jitter, col)
	for j in steps:
		_tri_index(b, c0, c0 + 1 + j, c0 + 1 + (j + 1) % steps)


# A ribbon along a line, blending width and colour from start to end. With belly, it is
# widest in the middle and comes to a point at both ends.
static func _band(b: Dictionary, path: Array, w0: float, w1: float, c0: Color, c1: Color, belly := false) -> void:
	var last := path.size() - 1
	var first: int = b["p"].size()
	for j in path.size():
		var t := float(j) / float(last)
		var side: Vector2 = (path[mini(j + 1, last)] - path[maxi(j - 1, 0)]).orthogonal().normalized()
		side *= lerpf(w0, w1, t) * 0.5 * (sqrt(sin(PI * t)) if belly else 1.0)
		var tone := c0.lerp(c1, t)
		_add_vertex(b, path[j] + side, tone)
		_add_vertex(b, path[j] - side, tone)
		if j > 0:
			var v := first + j * 2
			_tri_index(b, v - 2, v - 1, v)
			_tri_index(b, v - 1, v + 1, v)


static func _a(c: Color, alpha: float) -> Color:
	return Color(c.r, c.g, c.b, alpha)
