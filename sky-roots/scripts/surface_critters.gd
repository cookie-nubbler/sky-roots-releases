extends RefCounted

# Little animals hiding in the far-left grass. Sprites are rows of characters, one
# 2px cell per character ('.' is empty). Each run of cells gets a dark outline grown
# 2px first, so every outline sits under every colour of the sprite.

const CELL := 2.0
const OUTLINE := Color("#08110f")
const CREAM := Color("#f3e6c4")
const SCARE_X := 90.0
const CALM_X := 420.0
const CALM_SECONDS := 25.0
const ALERT_SECONDS := 0.45
const FLEE_END_X := -60.0
# A long frame would let a fast animal jump past the edge; cap every step.
const MAX_STEP := 0.5
const RNG_SEED := 7731
const ORDER := ["red", "grey", "hedgehog", "robin", "mouse"]

# Both squirrels share a shape and differ in colour.
const SQUIRREL_IDLE := [
	["...rLLr", "..rLLLRrR", ".rRLLRRR..RRRR.", "rRLRRRrR..RRRRR.", "rRLRRRr..RRKGRR.", "rRLRRRr..RRKKRRK", ".RLRRR..RRRRRR..", "..RRRRRRRRRRR..", ".RRRRRRRRRRRrr..", ".RRRRLLLLRRAA...", "..RRRLLLLRRA....", "...rRRLLLRRr....", "...rRRRRRRr.....", "...rr...rr......", "..rrr..rrr......"],
	["...RRRR", "..RRLLRRR", ".RRLRRRR..RRRR.", "RRLRRRRR..RRRRR.", "RRLRRRR..RRRRRR.", "RRLRRRR..RRRRRRK", ".RLRRR..RRRRRrr.", "..RRRRRRRRRRAA..", ".RRRRRRRRRRRAA..", ".RRRRLLLLRRR....", "..RRRLLLLRR.....", "...rRRLLLRRr....", "...rRRRRRRr.....", "...rr...rr......", "..rrr..rrr......"],
]
const SQUIRREL_RUN := [
	["...rLLr", "..rLLLRrR", ".rRLLRRR..RRRR.", "rRLRRRrR..RRRRR.", "rRLRRRr..RRKGRR.", "rRLRRRr..RRKKRRK", ".RLRRR..RRRRRR..", "..RRRRRRRRRRR..", ".RRRRRRRRRRRrr..", ".RRRRLLLLRRAA...", "..RRRLLLLRRA....", "...rRRLLLRRr....", "...rRRRRRRr.....", "..rr.....rr.....", ".rr.....rr......"],
	["...rLLr", "..rLLLRrR", ".rRLLRRR..RRRR.", "rRLRRRrR..RRRRR.", "rRLRRRr..RRKGRR.", "rRLRRRr..RRKKRRK", ".RLRRR..RRRRRR..", "..RRRRRRRRRRR..", ".RRRRRRRRRRRrr..", ".RRRRLLLLRRAA...", "..RRRLLLLRRA....", "...rRRLLLRRr....", "...rRRRRRRr.....", ".rr...rr........", "rr.....rr......."],
]

const KINDS := {
	"red": {
		"home": 120.0, "speed": 205.0, "delay": 2.4, "period": 1.1, "hop": 5.0, "rate": 3.0, "acorn": true,
		"palette": {"R": Color("#b4472a"), "r": Color("#6a2a18"), "L": Color("#e88a52"), "K": Color("#120a07"), "G": Color("#ffffff"), "A": Color("#c9a060")},
		"idle": SQUIRREL_IDLE,
		"run": SQUIRREL_RUN,
	},
	"grey": {
		"home": 215.0, "speed": 250.0, "delay": 1.8, "period": 0.9, "hop": 4.0, "rate": 3.4,
		"palette": {"R": Color("#7f8791"), "r": Color("#4b5058"), "L": Color("#c9ced4"), "K": Color("#120a07"), "G": Color("#ffffff"), "A": Color("#a9b0b8")},
		"idle": SQUIRREL_IDLE,
		"run": SQUIRREL_RUN,
	},
	"hedgehog": {
		"home": 285.0, "speed": 95.0, "delay": 1.8, "period": 1.4, "hop": 2.0, "rate": 6.0,
		"palette": {"S": Color("#6b4a33"), "s": Color("#b58a5c"), "B": Color("#d9bd94"), "K": Color("#120a07"), "G": Color("#ffffff"), "F": Color("#3b2a20")},
		"idle": [
			["..sSsSsS", ".sSsSsSsSsS", "sSsSsSsSsSSB", "SsSsSsSsSBBKGB", "SsSsSsSSSBBBBK", "SSsSsSSSSBBBBB", "sSsSsSSSBBBB", ".SSSSSSSSBB", "..FF..FF.F"],
			["..sSsSsS", ".sSsSsSsSsS", "sSsSsSsSsSSB", "SsSsSsSsSBBKGB", "SsSsSsSSSBBBBB", "SSsSsSSSSBBBBB", "sSsSsSSSBBBB", ".SSSSSSSSBB", "...FF.FF.."],
		],
		"run": [
			["..sSsSsS", ".sSsSsSsSsS", "sSsSsSsSsSSB", "SsSsSsSsSBBKGB", "SsSsSsSSSBBBBK", "SSsSsSSSSBBBBB", "sSsSsSSSBBBB", ".SSSSSSSSBB", "F.FF..F.F."],
			["..sSsSsS", ".sSsSsSsSsS", "sSsSsSsSsSSB", "SsSsSsSsSBBKGB", "SsSsSsSSSBBBBK", "SSsSsSSSSBBBBB", "sSsSsSSSBBBB", ".SSSSSSSSBB", ".F.FF..FF."],
		],
	},
	"robin": {
		"home": 165.0, "speed": 220.0, "delay": 2.8, "period": 0.5, "hop": 0.0, "rate": 8.0, "flies": true,
		"palette": {"b": Color("#6b4a2e"), "o": Color("#d9582c"), "d": Color("#2a2118"), "K": Color("#120a07"), "G": Color("#ffffff"), "Y": Color("#e0b040")},
		"idle": [
			["....bbb", "...bbbbb", "..bbbbKGY", "..bbbbbbb", ".bbbbooo.", ".bbboooo.", "..booo..", "...d.d."],
			["....bbb", "...bbbbb", "..bbbbKG.", "..bbbbbbY", ".bbbbooo.", ".bbboooo.", "..booo..", "...d.d."],
		],
		"run": [
			["b...bbb", "bb.bbbb", "bbbbbKGY", ".bbbbbbb", ".bbboooo", "..oooo.", "...oo..", "...d.d."],
			["...bbb.", "....bbb", "..bbbbKGY", "bbbbbbbb.", "bbboooo.", "..oooo..", "...d.d..", "........."],
		],
	},
	"mouse": {
		"home": 60.0, "speed": 240.0, "delay": 1.3, "period": 0.7, "hop": 3.0, "rate": 5.0,
		"palette": {"m": Color("#8a7560"), "M": Color("#b9a68a"), "p": Color("#d98b8b"), "K": Color("#120a07"), "G": Color("#ffffff"), "t": Color("#a38f7a")},
		"idle": [
			["...pp", "..mmmmm", "tmmmmmKG", "ttmmmmmp", ".tmmmmMM", "..m.mm."],
			["...pp", "..mmmmm", "tmmmmmKG", ".tmmmmmp", "..mmmmM", ".m...m."],
		],
		"run": [
			["...pp", "..mmmmm", "tmmmmmKG", "ttmmmmmp", ".tmmmmMM", "mm.mm.."],
			["...pp", "..mmmmm", "tmmmmmKG", "ttmmmmmp", ".tmmmmMM", ".m.mm..."],
		],
	},
	"acorn": {
		"palette": {"r": Color("#5a3418"), "A": Color("#d9a24e")},
		"idle": [["rrrr", "AAAA", ".AA."]],
	},
	"bubble": {
		"palette": {"c": CREAM},
		"idle": [["cc", "cc", "cc", "..", "cc"]],
	},
}

var _critters: Array[Critter] = []
var _rng := RandomNumberGenerator.new()
var _away := 0.0
var _cache := {}


func _init() -> void:
	_rng.seed = RNG_SEED
	for kind in ORDER:
		var spec: Dictionary = KINDS[kind]
		var c := Critter.new()
		c.kind = kind
		c.home = spec.home
		c.x = spec.home
		c.speed = spec.speed
		c.delay = spec.delay
		c.hop = spec.hop
		c.rate = spec.rate
		c.flies = spec.get("flies", false)
		c.carries_acorn = spec.get("acorn", false)
		c.period = spec.period * _rng.randf_range(0.9, 1.1)
		c.clock = _rng.randf() * c.period
		_critters.append(c)


# Advances every animal's state. Cheap for delta 0; large deltas are capped.
func update(delta: float, view: Rect2) -> void:
	var dt := clampf(delta, 0.0, MAX_STEP) if is_finite(delta) else 0.0
	var near := view.position.x <= SCARE_X
	var far := view.position.x > CALM_X
	var any_gone := false
	for c in _critters:
		if c.state == "gone":
			any_gone = true
	if not any_gone:
		_away = 0.0
	elif far:
		_away += dt
		if _away >= CALM_SECONDS:
			_reset_all()
	for c in _critters:
		_advance(c, dt, near)


func draw(canvas: CanvasItem, offset: Vector2, surface: Callable) -> void:
	for c in _critters:
		if c.carries_acorn and c.acorn_down:
			var acorn_ground: float = surface.call(c.acorn_x)
			draw_sprite(canvas, "acorn", "idle", 0, Vector2(c.acorn_x - 4.0 + offset.x, acorn_ground - 6.0 + offset.y), false)
		if c.state == "gone":
			continue
		var set_name := "run" if c.state == "fleeing" else "idle"
		var data := _sprite(c.kind, set_name, _frame_index(c))
		var ground: float = surface.call(c.x)
		var lift := 2.0 if c.state == "alert" else 0.0
		var feet := Vector2(c.x + offset.x + _wiggle(c), ground + offset.y - lift + _hop(c))
		var top_left := Vector2(feet.x - float(data.w) * CELL * 0.5, feet.y - float(data.h) * CELL)
		_draw_runs(canvas, data, top_left, c.facing < 0.0)
		if c.state == "alert":
			# The "!" pops up over the first 0.12s of the alert.
			var pop := 3.0 * clampf((ALERT_SECONDS - c.alert_t) / 0.12, 0.0, 1.0)
			draw_sprite(canvas, "bubble", "idle", 0, Vector2(feet.x - 2.0, top_left.y - 14.0 - pop), false)


func states() -> Array[String]:
	var out: Array[String] = []
	for c in _critters:
		out.append(c.state)
	return out


# Public so a preview can draw one frame at any scale. top_left is in the
# caller's coordinates; flip mirrors the frame left-right.
func draw_sprite(canvas: CanvasItem, kind: String, set_name: String, index: int, top_left: Vector2, flip: bool) -> void:
	_draw_runs(canvas, _sprite(kind, set_name, index), top_left, flip)


func _advance(c: Critter, dt: float, near: bool) -> void:
	match c.state:
		"idle":
			c.clock += dt
			if near:
				if c.wait < 0.0:
					c.wait = c.delay
				c.wait -= dt
				if c.wait <= 0.0:
					c.wait = -1.0
					c.state = "alert"
					c.alert_t = ALERT_SECONDS
			elif c.wait >= 0.0:
				# Looking away mid-wait halves the wait, so a glance doesn't cost the whole delay.
				c.wait = c.delay * 0.5
		"alert":
			c.alert_t -= dt
			if c.alert_t <= 0.0:
				c.state = "fleeing"
				c.facing = -1.0
				if c.carries_acorn:
					c.acorn_down = true
					c.acorn_x = c.x
		"fleeing":
			c.x -= c.speed * dt
			c.hop_phase += dt * c.rate
			if c.flies:
				c.fly = minf(c.fly + 60.0 * dt, 80.0)
			if c.x < FLEE_END_X:
				c.state = "gone"


func _reset_all() -> void:
	for c in _critters:
		c.state = "idle"
		c.x = c.home
		c.facing = 1.0
		c.wait = -1.0
		c.alert_t = 0.0
		c.hop_phase = 0.0
		c.fly = 0.0
		c.acorn_down = false
	_away = 0.0


func _frame_index(c: Critter) -> int:
	if c.state == "fleeing":
		return int(c.hop_phase * 2.0) % 2
	if c.state == "alert":
		return 0
	return int(c.clock / c.period) % 2


# Vertical lift: bounding hops while running, a small hop for the robin when idle.
func _hop(c: Critter) -> float:
	if c.state == "fleeing":
		return -c.fly if c.flies else -absf(sin(c.hop_phase * PI)) * c.hop
	if c.state == "idle" and c.flies:
		return -absf(sin(c.clock * PI / c.period)) * 2.0
	return 0.0


# Hedgehog snuffles a few px forward and back while idle.
func _wiggle(c: Critter) -> float:
	if c.state == "idle" and c.kind == "hedgehog":
		return sin(c.clock * 2.5) * 2.0
	return 0.0


func _draw_runs(canvas: CanvasItem, data: Dictionary, top_left: Vector2, flip: bool) -> void:
	var runs: PackedFloat32Array = data.runs
	var colours: Array[Color] = data.colours
	var wide: float = data.w
	var count := runs.size()
	# Outline first: a run grown 2px on every side is exactly the union of its grown cells.
	for i in range(0, count, 4):
		var x: float = wide - runs[i] - runs[i + 2] if flip else runs[i]
		canvas.draw_rect(Rect2(top_left.x + x * CELL - 2.0, top_left.y + runs[i + 1] * CELL - 2.0, runs[i + 2] * CELL + 4.0, CELL + 4.0), OUTLINE)
	for i in range(0, count, 4):
		var x: float = wide - runs[i] - runs[i + 2] if flip else runs[i]
		canvas.draw_rect(Rect2(top_left.x + x * CELL, top_left.y + runs[i + 1] * CELL, runs[i + 2] * CELL, CELL), colours[int(runs[i + 3])])


# Parses one frame into runs of [x, y, length, colour index]. Frames of one kind share
# a box size and bottom edge, so swapping frames does not make the animal jump.
func _sprite(kind: String, set_name: String, index: int) -> Dictionary:
	var key := "%s/%s/%d" % [kind, set_name, index]
	if _cache.has(key):
		return _cache[key]
	var spec: Dictionary = KINDS[kind]
	var tall := 0
	var wide := 0
	for set_key in ["idle", "run"]:
		if not spec.has(set_key):
			continue
		for frame in spec[set_key]:
			tall = maxi(tall, frame.size())
			for row in frame:
				wide = maxi(wide, row.length())
	var rows: Array = spec[set_name][index]
	var colours: Array[Color] = []
	var index_of := {}
	for ch in spec.palette:
		index_of[ch] = colours.size()
		colours.append(spec.palette[ch])
	var runs := PackedFloat32Array()
	var top_pad := tall - rows.size()
	for y in rows.size():
		var row: String = rows[y]
		var x := 0
		while x < row.length():
			var ch := row[x]
			if not index_of.has(ch):
				x += 1
				continue
			var start := x
			while x < row.length() and row[x] == ch:
				x += 1
			runs.append_array(PackedFloat32Array([float(start), float(y + top_pad), float(x - start), float(index_of[ch])]))
	var result := {"runs": runs, "colours": colours, "w": wide, "h": tall}
	_cache[key] = result
	return result


class Critter:
	var kind := ""
	var home := 0.0
	var x := 0.0
	var speed := 0.0
	var delay := 1.0
	var hop := 0.0
	var rate := 3.0
	var flies := false
	var carries_acorn := false
	var state := "idle"
	var facing := 1.0
	var period := 1.0
	var clock := 0.0
	var wait := -1.0
	var alert_t := 0.0
	var hop_phase := 0.0
	var fly := 0.0
	var acorn_down := false
	var acorn_x := 0.0
