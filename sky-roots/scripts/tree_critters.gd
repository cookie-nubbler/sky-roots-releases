extends RefCounted

# Animals that move into the lobby's upgrade tree. Each one arrives (flying, climbing
# or fading in), then keeps small habits. One clock drives every habit, so a given
# moment always draws the same picture.

const RootArt := preload("res://scripts/root_art.gd")
const PixelArt := preload("res://scripts/pixel_art.gd")
const SurfaceCritters := preload("res://scripts/surface_critters.gd")

const KINDS := ["bluetit", "squirrel", "butterflies", "owl", "woodpecker", "dormouse", "bat", "nest", "raccoon"]
const FLYERS := ["bluetit", "owl", "woodpecker", "bat", "nest"]
const CLIMBERS := ["squirrel", "dormouse", "raccoon"]
const PIXEL := 2.0
const OUTLINE := 2.0
const MAX_DELTA := 0.1
# Flyers start this far from home (relative to "at") and curve in.
const FLY_FROM := Vector2(420.0, -160.0)
const FLY_BEND := Vector2(130.0, -170.0)
const CLIMB_SPEED := 70.0
const FADE_SECONDS := 2.0
# Animals that were already home start this far in the past, so they never look arriving.
const LONG_AGO := 1000.0
const BUTTERFLY_WINGS := [Color("#f09a4a"), Color("#f6e7c8"), Color("#b9a2e0")]

const BLUETIT_PALETTE := {
	"U": Color("#3f7fc4"), "V": Color("#8fc0ea"), "Y": Color("#f2d03b"), "W": Color("#f5f2e8"),
	"K": Color("#120a07"), "G": Color("#8a7a5a"), "d": Color("#4a3a2a"),
}
const BLUETIT_STAND := ["...UUUU..", "..UUUUWK.", "..UUUWWWG", ".UUVUYYYY", "UUUUUYYYY", "UUUUUYYY.", ".UUUUYY..", "..dd.dd.."]
const BLUETIT_FLICK := ["...UUUU..", "..UUUUWK.", "..UUUWWWG", "VUVUUYYYY", "UUUUUYYYY", "UUUUUYYY.", ".UUUUYY..", "..dd.dd.."]
const BLUETIT_FLY_UP := ["V..UUUU..", ".VUUUWWK.", "..UUUWWWG", "VUUUUYYYY", "UUUUUYYYY", "UUUUUYYY.", ".UUUUYY..", "..dd.dd.."]
const BLUETIT_FLY_DOWN := ["...UUUU..", "..UUUWWK.", "..UUUWWWG", ".UUUUYYYY", "UUUUUYYYY", "VUUUUYYY.", "VUUUUYY..", "..dd.dd.."]

const BUTTERFLY_OPEN := ["LL.K.LL", "WWwKwWW", ".WwKwW.", ".WWKWW.", "..wKw.."]
const BUTTERFLY_SHUT := ["...K...", "..WKW..", "..WKW..", "..wKw..", "...K..."]

const OWL_PALETTE := {
	"B": Color("#5b3a22"), "b": Color("#7a5030"), "L": Color("#9a6a3e"), "F": Color("#e8d9b5"),
	"A": Color("#f2a726"), "a": Color("#1a0f08"), "Y": Color("#d89a3a"), "C": Color("#d9c49c"),
	"d": Color("#6b4526"),
}
const OWL_OPEN := [
	".B.........B.", "BBB.......BBB", "BLBBBBBBBBBBB", "BFFFFFFFFFFFB", "BFAAAFFFAAAFB",
	"BFAaAFFFAaAFB", "BFFFFYYYFFFFB", "BBFFFFFFFFFBB", "bBCdCCdCCdCBb", "bBCCdCCCCdCCB",
	"bBdCCdCCCdCdB", "bbBdCCdCCdCBb", "bBBBBCCCBBBBb", ".bBBBBBBBBBb.", "...YY...YY...",
]
const OWL_SHUT := [
	".B.........B.", "BBB.......BBB", "BLBBBBBBBBBBB", "BFFFFFFFFFFFB", "BFaaaFFFaaaFB",
	"BFFFFFFFFFFFB", "BFFFFYYYFFFFB", "BBFFFFFFFFFBB", "bBCdCCdCCdCBb", "bBCCdCCCCdCCB",
	"bBdCCdCCCdCdB", "bbBdCCdCCdCBb", "bBBBBCCCBBBBb", ".bBBBBBBBBBb.", "...YY...YY...",
]
const OWL_TURNED := [
	".B.........B.", "BBB.......BBB", "BLBBBBBBBBBBB", "BFFFFFFFFFFFB", "BAAAFFFAAAFFB",
	"BAaAFFFAaAFFB", "BFFFYYYFFFFFB", "BBFFFFFFFFFBB", "bBCdCCdCCdCBb", "bBCCdCCCCdCCB",
	"bBdCCdCCCdCdB", "bbBdCCdCCdCBb", "bBBBBCCCBBBBb", ".bBBBBBBBBBb.", "...YY...YY...",
]
const OWL_FLY_UP := [
	".B.........B.", "BBB.......BBB", "BLBBBBBBBBBBB", "BFFFFFFFFFFFB", "BFAAAFFFAAAFB",
	"BFAaAFFFAaAFB", "BFFFFYYYFFFFB", "BBFFFFFFFFFBB", "BBCdCCdCCdCBB", "BbCCdCCCCdCCb",
	"BBdCCdCCCdCBB", ".bBdCCdCCdCB.", "..BBCCCCCBBB.", "...bBBBBBb...", "...YY...YY...",
]
const OWL_FLY_DOWN := [
	".B.........B.", "BBB.......BBB", "BLBBBBBBBBBBB", "BFFFFFFFFFFFB", "BFAAAFFFAAAFB",
	"BFAaAFFFAaAFB", "BFFFFYYYFFFFB", "BBFFFFFFFFFBB", "bBCdCCdCCdCBb", "BBCCdCCCCdCCB",
	"BBdCCdCCCdCBB", "bBBdCCdCCdBBb", "bbBBBCCCBBBbb", "..bBBBBBBBb..", "...YY...YY...",
]

const WOODPECKER_PALETTE := {
	"K": Color("#1d1d22"), "w": Color("#f1efe6"), "R": Color("#d6303a"), "e": Color("#fff6d6"),
	"G": Color("#5a5a60"), "N": Color("#7a6f5a"),
}
const WOODPECKER_REST := [
	"..RRRR...", ".RRRReKK.", "GKKwwwwwK", "..KwKwwwK", "...KwwKwK", "...KwKwwK",
	"...KwwwwK", "...KKKwwK", "....KwwK.", "....KKKK.", "..NN.NN..",
]
const WOODPECKER_PECK := [
	"...RRRR..", "..RRRReK.", "..GKwwwwK", "..KwKwwwK", "...KwwKwK", "...KwKwwK",
	"...KwwwwK", "...KKKwwK", "....KwwK.", "....KKKK.", "..NN.NN..",
]

const DORMOUSE_PALETTE := {
	"Y": Color("#e0a84a"), "y": Color("#b07a2e"), "c": Color("#f2dca8"), "K": Color("#120a07"),
	"G": Color("#5f9a3a"), "g": Color("#3f6e2a"),
}
const DORMOUSE_SLEEP_IN := [
	"....YYYY.....", "...YYYYYY....", "..YYKKYYYY...", "..YcccYYYYY..", "gGGyYYYYYYYGg",
	"GgGGGGgGGGGgG", ".ggGgGGGgGgg.", "..ggggggggg..",
]
const DORMOUSE_SLEEP_OUT := [
	"....YYYY.....", "...YYYYYY....", "..YYKKYYYY...", "..YYYYYYYYY..", "gGGyYYYYYYYGg",
	"GgGGGGgGGGGgG", ".ggGgGGGgGgg.", "..ggggggggg..",
]
const DORMOUSE_RUN_A := ["...YYYY..", "..YYYYKY.", ".cYYYYYYY", "yYYYYYYY.", "yYYYYYYY.", "Y.YY.YY.."]
const DORMOUSE_RUN_B := ["...YYYY..", "..YYYYKY.", ".cYYYYYYY", "yYYYYYYY.", "yYYYYYYY.", ".YY.YY.Y."]

const BAT_PALETTE := {
	"P": Color("#3d2e4c"), "W": Color("#5d4676"), "L": Color("#8a6fa6"), "F": Color("#a5806f"),
	"T": Color("#3a2228"), "k": Color("#3a2228"), "e": Color("#ffe08a"), "d": Color("#c9a18e"),
}
const BAT_REST := [
	".....d...d.....",
	".....WWPWW.....",
	"....WLLPLLW....",
	"...WWLLPLLWW...",
	"...WLLLPLLLW...",
	"...WLLLPLLLW...",
	"...WLLLPLLLW...",
	"...WWLLPLLWW...",
	"....WWWPWWW....",
	"....FFFFFFF....",
	"....FkFFFkF....",
	"....FFFTFFF....",
	".....FFFFF.....",
	".....F...F.....",
	".....F...F.....",
]
const BAT_OPEN := [
	".....d...d.....",
	".....WWPWW.....",
	"....WLLPLLW....",
	"...WWLLPLLWW...",
	"...WLLLPLLLW...",
	"...WLLLPLLLW...",
	"...WLLLPLLLW...",
	"...WWLLPLLWW...",
	"....WWWPWWW....",
	"....FFFFFFF....",
	"....FeFFFeF....",
	"....FFFTFFF....",
	".....FFFFF.....",
	".....F...F.....",
	".....F...F.....",
]
const BAT_STRETCH := [
	".....d...d.....",
	".....WWPWW.....",
	"....WLLPLLWWW..",
	"...WWLLPLLLLWWW",
	"...WLLLPLLLLLLW",
	"...WLLLPLLLLWLW",
	"...WLLLPLLLW.W.",
	"...WWLLPLLWW...",
	"....WWWPWWW....",
	"....FFFFFFF....",
	"....FeFFFeF....",
	"....FFFTFFF....",
	".....FFFFF.....",
	".....F...F.....",
	".....F...F.....",
]
const BAT_FLY_UP := [
	"WW...........WW",
	"WLW...F.F...WLW",
	"WLLW..FFF..WLLW",
	"WLLLW.eFe.WLLLW",
	".WLLLWFTFWLLLW.",
	"..WLLLPPPLLLW..",
	"...WWLPPPLWW...",
	".....WPPPW.....",
	"......d.d......",
]
const BAT_FLY_DOWN := [
	"......F.F......",
	"......FFF......",
	"......eFe......",
	"....WWFTFWW....",
	"..WWLLPPPLLWW..",
	".WLLLLPPPLLLLW.",
	"WLLLWWPPPWWLLLW",
	"WLWW..PPP..WWLW",
	"WW....d.d....WW",
]

const NEST_PALETTE := {
	"c": Color("#e8dcb0"), "K": Color("#120a07"), "O": Color("#e8842a"), "D": Color("#4a2e18"),
	"T": Color("#8c6239"), "h": Color("#b07a48"),
}
const NEST_LEFT_OPEN := [
	"...O..........", "..cKcc..cKcc..", "..cccc..cccc..", "DTTDTTTTTTDTTD", "TDTTDTTTTDTTDT",
	".DDTTDDTTDDTD.", "...DDDDDDDD...",
]
const NEST_RIGHT_OPEN := [
	".........O....", "..cKcc..cKcc..", "..cccc..cccc..", "DTTDTTTTTTDTTD", "TDTTDTTTTDTTDT",
	".DDTTDDTTDDTD.", "...DDDDDDDD...",
]
const PARENT_PALETTE := {
	"N": Color("#7a4a2a"), "n": Color("#3a2415"), "T": Color("#c9975e"), "K": Color("#120a07"),
	"O": Color("#e8842a"),
}
const PARENT_SIT := ["..NNNN..", ".NNNNNKO", "NNNNNNNN", "NnNTTTNN", "NnTTTTTN", ".NTTTTN.", "..NN.NN."]
const PARENT_FLY_UP := ["NN....NN", ".NNNNNKO", "NNNNNNNN", "NnNTTTNN", ".NTTTTN.", "..TTTT..", "...NN..."]
const PARENT_FLY_DOWN := ["..NNNN..", ".NNNNNKO", "NNNNNNNN", "NnNTTTNN", "NNNTTTNN", "NN.TTTNN", "...NN..."]

const RACCOON_PALETTE := {
	"G": Color("#82858f"), "g": Color("#565a64"), "L": Color("#d5d7da"), "K": Color("#25232b"),
	"C": Color("#efe6d3"), "A": Color("#ffc04a"),
}
const RACCOON_OPEN := [
	".................G...G...",
	"................GLGGGLG..",
	".....GGGGGGG....GGGGGGG..",
	"...GGGLLLGGGGGGGGLLLLLGG.",
	"..GGLLLGGGGGGGGGLKKLKKLG.",
	".GGGGGGGGGGGGGGGKKAKAKKG.",
	".GgGGGGGGGGGGGGGGLLLLLG..",
	".GggGGGGGGGGGGGGgLCKCL...",
	".LL.gggggggggggg..CCC....",
	".KK..gg.....KK...KK......",
	".LL..gg.....KK...KK......",
	".KK......................",
	".LL......................",
	".KK......................",
]
const RACCOON_SHUT := [
	".................G...G...",
	"................GLGGGLG..",
	".....GGGGGGG....GGGGGGG..",
	"...GGGLLLGGGGGGGGLLLLLGG.",
	"..GGLLLGGGGGGGGGLKKLKKLG.",
	".GGGGGGGGGGGGGGGKKKKKKKG.",
	".GgGGGGGGGGGGGGGGLLLLLG..",
	".GggGGGGGGGGGGGGgLCKCL...",
	".LL.gggggggggggg..CCC....",
	".KK..gg.....KK...KK......",
	".LL..gg.....KK...KK......",
	".KK......................",
	".LL......................",
	".KK......................",
]
const RACCOON_LEFT := [
	".................G...G...",
	"................GLGGGLG..",
	".....GGGGGGG....GGGGGGG..",
	"...GGGLLLGGGGGGGGLLLLLGG.",
	"..GGLLLGGGGGGGGGLKKLKKLG.",
	".GGGGGGGGGGGGGGGKKAKAKKG.",
	".GgGGGGGGGGGGGGGGLLLLLG..",
	".GggGGGGGGGGGGGGgLCKCL...",
	".LL.gggggggggggg..CCC....",
	".KK..gg.....KK...KK......",
	".LL..gg.....KK...KK......",
	"KK.......................",
	"LL.......................",
	"KK.......................",
]
const RACCOON_RIGHT := [
	".................G...G...",
	"................GLGGGLG..",
	".....GGGGGGG....GGGGGGG..",
	"...GGGLLLGGGGGGGGLLLLLGG.",
	"..GGLLLGGGGGGGGGLKKLKKLG.",
	".GGGGGGGGGGGGGGGKKAKAKKG.",
	".GgGGGGGGGGGGGGGGLLLLLG..",
	".GggGGGGGGGGGGGGgLCKCL...",
	".LL.gggggggggggg..CCC....",
	".KK..gg.....KK...KK......",
	"..LL.gg.....KK...KK......",
	"..KK.....................",
	"...LL....................",
	"...KK....................",
]

var _clock := 0.0
var _animals := {}
var _sprites := {}
var _anchors := {}
var _canvas: CanvasItem
var _offset := Vector2.ZERO
var _sway := Callable()
var _heading := Vector2.ZERO


func _init() -> void:
	_add("bluetit_stand", [BLUETIT_STAND, BLUETIT_FLICK], _fixed(BLUETIT_PALETTE), Vector2(4.5, 8.0))
	_add("bluetit_fly", [BLUETIT_FLY_UP, BLUETIT_FLY_DOWN], _fixed(BLUETIT_PALETTE), Vector2(4.5, 8.0))
	_add("squirrel_idle", SurfaceCritters.SQUIRREL_IDLE, _fixed(SurfaceCritters.KINDS["red"]["palette"]), Vector2(6.0, 15.0))
	_add("squirrel_run", SurfaceCritters.SQUIRREL_RUN, _fixed(SurfaceCritters.KINDS["red"]["palette"]), Vector2(6.0, 15.0))
	_add("butterfly", [BUTTERFLY_OPEN, BUTTERFLY_SHUT], Callable(self, "_wings"), Vector2(3.5, 2.5))
	_add("owl_home", [OWL_OPEN, OWL_SHUT, OWL_TURNED], _fixed(OWL_PALETTE), Vector2(6.5, 15.0))
	_add("owl_fly", [OWL_FLY_UP, OWL_FLY_DOWN], _fixed(OWL_PALETTE), Vector2(6.5, 15.0))
	_add("woodpecker", [WOODPECKER_REST, WOODPECKER_PECK], _fixed(WOODPECKER_PALETTE), Vector2(2.5, 11.0))
	_add("dormouse_sleep", [DORMOUSE_SLEEP_IN, DORMOUSE_SLEEP_OUT], _fixed(DORMOUSE_PALETTE), Vector2(6.5, 8.0))
	_add("dormouse_run", [DORMOUSE_RUN_A, DORMOUSE_RUN_B], _fixed(DORMOUSE_PALETTE), Vector2(4.5, 6.0))
	_add("bat", [BAT_REST, BAT_OPEN, BAT_STRETCH], _fixed(BAT_PALETTE), Vector2(7.5, 0.0))
	_add("bat_fly", [BAT_FLY_UP, BAT_FLY_DOWN], _fixed(BAT_PALETTE), Vector2(7.5, 0.0))
	_add("nest", [NEST_LEFT_OPEN, NEST_RIGHT_OPEN], _fixed(NEST_PALETTE), Vector2(7.0, 7.0))
	_add("parent", [PARENT_SIT, PARENT_FLY_UP, PARENT_FLY_DOWN], _fixed(PARENT_PALETTE), Vector2(3.5, 7.0))
	_add("raccoon", [RACCOON_OPEN, RACCOON_SHUT, RACCOON_LEFT, RACCOON_RIGHT], _fixed(RACCOON_PALETTE), Vector2(10.0, 9.0))


# Sets who is in the tree. "homes" maps kind -> {"at", "path"} in map coordinates.
func update(delta: float, homes: Dictionary, arrive: bool) -> void:
	_clock += minf(delta, MAX_DELTA)
	for kind in _animals.keys():
		if not homes.has(kind):
			_animals.erase(kind)
	for kind in KINDS:
		if not homes.has(kind):
			continue
		var home: Dictionary = homes[kind]
		if not _animals.has(kind):
			_animals[kind] = {
				"born": _clock if arrive else _clock - LONG_AGO,
				"phase": float(KINDS.find(kind)) * 2.3 + RootArt.noise(KINDS.find(kind), 5) * 0.8,
			}
		var rec: Dictionary = _animals[kind]
		rec["at"] = home["at"]
		rec["path"] = _path_of(home)
		rec["duration"] = _duration(kind, rec["path"])
		rec["arriving"] = _age(rec) < float(rec["duration"])


func draw(canvas: CanvasItem, offset: Vector2, sway: Callable) -> void:
	_canvas = canvas
	_offset = offset
	_sway = sway
	for kind in KINDS:
		if _animals.has(kind):
			_draw_kind(kind, _animals[kind])


func states() -> Dictionary:
	var result := {}
	for kind in _animals:
		result[kind] = "arriving" if _animals[kind]["arriving"] else "home"
	return result


func _draw_kind(kind: String, rec: Dictionary) -> void:
	match kind:
		"bluetit":
			_draw_bluetit(rec)
		"squirrel":
			_draw_squirrel(rec)
		"butterflies":
			_draw_butterflies(rec)
		"owl":
			_draw_owl(rec)
		"woodpecker":
			_draw_woodpecker(rec)
		"dormouse":
			_draw_dormouse(rec)
		"bat":
			_draw_bat(rec)
		"nest":
			_draw_nest(rec)
		"raccoon":
			_draw_raccoon(rec)


func _draw_bluetit(rec: Dictionary) -> void:
	var at: Vector2 = rec["at"]
	if rec["arriving"]:
		var here := _flight(at, _progress(rec))
		_put("bluetit_fly", _flap(rec, 0.12), here, _heading.x < 0.0, false)
		return
	var t := _time(rec)
	var hop := 0.0
	if _within(t, 3.4, 0.0, 0.3):
		hop = sin(fposmod(t, 3.4) / 0.3 * PI) * 3.0
	var turned := int(floor(t / 4.5)) % 2 == 1
	var flick := 1 if _within(t, 11.0, 9.6, 0.25) else 0
	_put("bluetit_stand", flick, at + Vector2(0.0, -hop), turned, true)


func _draw_squirrel(rec: Dictionary) -> void:
	var at: Vector2 = rec["at"]
	var t := _time(rec)
	if rec["arriving"]:
		_climb("squirrel_run", rec, int(t / 0.12) % 2)
		return
	if _within(t, 8.0, 0.0, 1.4):
		var u := fposmod(t, 8.0) / 1.4
		var along := sin(u * PI) * 14.0
		_put("squirrel_run", int(t / 0.12) % 2, at + Vector2(along, 0.0), cos(u * PI) < 0.0, true)
		return
	_put("squirrel_idle", 1 if _within(t, 3.0, 0.0, 0.3) else 0, at, false, true)


func _draw_butterflies(rec: Dictionary) -> void:
	var at: Vector2 = rec["at"]
	var t := _time(rec)
	var fade := _progress(rec)
	for index in range(3):
		var p := float(index) * 2.1
		# Slow loops, kept within about 90px of "at".
		var drift := Vector2(
			cos(t * 0.09 + p) * 62.0 + sin(t * 0.23 + p * 2.0) * 10.0,
			sin(t * 0.13 + p * 1.7) * 26.0 - 22.0
		)
		var wing := int(t / 0.3 + float(index)) % 2
		_put("butterfly", wing, at + drift, false, true, fade, BUTTERFLY_WINGS[index])


func _draw_owl(rec: Dictionary) -> void:
	var at: Vector2 = rec["at"]
	var t := _time(rec)
	if rec["arriving"]:
		var here := _flight(at, _progress(rec))
		_put("owl_fly", _flap(rec, 0.35), here, false, false)
		return
	var frame := 0
	if _within(t, 7.0, 6.2, 0.15):
		frame = 1
	if _within(t, 19.0, 12.0, 1.6):
		frame = 2
	if _within(t, 23.0, 16.0, 3.0):
		frame = 1
	_put("owl_home", frame, at, false, true)


func _draw_woodpecker(rec: Dictionary) -> void:
	var at: Vector2 = rec["at"]
	var t := _time(rec)
	if rec["arriving"]:
		var here := _flight(at, _progress(rec))
		# The woodpecker faces left, so it is mirrored when it moves right.
		_put("woodpecker", 0, here, _heading.x > 0.0, false)
		return
	var peck := 0
	if _within(t, 4.5, 0.0, 1.2):
		peck = int(t / 0.08) % 2
	_put("woodpecker", peck, at, false, true)


func _draw_dormouse(rec: Dictionary) -> void:
	var t := _time(rec)
	if rec["arriving"]:
		_climb("dormouse_run", rec, int(t / 0.12) % 2)
		return
	_put("dormouse_sleep", int(t / 1.8) % 2, rec["at"], false, true)


func _draw_bat(rec: Dictionary) -> void:
	var at: Vector2 = rec["at"]
	var t := _time(rec)
	if rec["arriving"]:
		var here := _flight(at, _progress(rec))
		_put("bat_fly", _flap(rec, 0.14), here, false, false)
		return
	var frame := 0
	if _within(t, 9.0, 6.0, 1.0):
		frame = 1
	elif _within(t, 14.0, 10.0, 0.8):
		frame = 2
	_put("bat", frame, at, false, true)


func _draw_nest(rec: Dictionary) -> void:
	var at: Vector2 = rec["at"]
	var t := _time(rec)
	var rim := at + Vector2(0.0, -8.0)
	_put("nest", int(t / 0.7) % 2, at, false, true, _progress(rec))
	if rec["arriving"]:
		var here := _flight(rim, _progress(rec))
		_put("parent", 1 + _flap(rec, 0.12), here, _heading.x < 0.0, false)
		return
	# Every 26 seconds the parent flies off for a few seconds, then comes back.
	var cycle := fposmod(t, 26.0)
	if cycle < 1.4:
		var leaving := _flight(rim, 1.0 - cycle / 1.4)
		_put("parent", 1 + int(t / 0.14) % 2, leaving, false, false)
	elif cycle < 4.4:
		pass
	elif cycle < 5.8:
		var returning := _flight(rim, (cycle - 4.4) / 1.4)
		_put("parent", 1 + int(t / 0.14) % 2, returning, true, false)
	else:
		_put("parent", 0, rim, false, true)


func _draw_raccoon(rec: Dictionary) -> void:
	var t := _time(rec)
	var frame := _raccoon_frame(t)
	if rec["arriving"]:
		_climb("raccoon", rec, frame)
		return
	_put("raccoon", frame, rec["at"], false, true)


func _raccoon_frame(t: float) -> int:
	if _within(t, 6.0, 5.6, 0.2):
		return 1
	var swing := sin(t * 0.9)
	if swing < -0.45:
		return 2
	if swing > 0.45:
		return 3
	return 0


# Walks a climber up its path at a steady speed, facing the way it climbs.
func _climb(name: String, rec: Dictionary, frame: int) -> void:
	var path: PackedVector2Array = rec["path"]
	var distance := minf(_age(rec) * CLIMB_SPEED, _length(path))
	var here := _along(path, distance)
	var before := _along(path, maxf(distance - 1.0, 0.0))
	_put(name, frame, here, here.x < before.x, true)


# Draws one frame with its anchor cell on "point". Swayed points ride the wind.
func _put(
	name: String, frame: int, point: Vector2, mirrored: bool, swayed: bool,
	alpha := 1.0, colour := Color.WHITE
) -> void:
	var screen := point + _offset
	if swayed:
		var shift: Vector2 = _sway.call(point)
		screen += shift
	var sprite: PixelArt.Sprite = _sprites[name][frame]
	var anchor: Vector2 = _anchors[name]
	var local := Vector2(sprite.size.x - anchor.x if mirrored else anchor.x, anchor.y)
	var corner := (screen - local * PIXEL).round()
	sprite.draw_outline(_canvas, corner, PIXEL, OUTLINE, mirrored, alpha)
	sprite.draw_colours(_canvas, colour, corner, PIXEL, mirrored, alpha)


func _add(name: String, frames: Array, palette_maker: Callable, anchor: Vector2) -> void:
	var width := 0
	for frame in frames:
		for row in frame:
			width = maxi(width, String(row).length())
	var made: Array = []
	for frame in frames:
		var rows: Array[String] = []
		for row in frame:
			rows.append(String(row).rpad(width, "."))
		made.append(PixelArt.Sprite.new(rows, palette_maker))
	_sprites[name] = made
	_anchors[name] = anchor


func _fixed(palette: Dictionary) -> Callable:
	return func(_colour: Color) -> Dictionary: return palette


func _wings(colour: Color) -> Dictionary:
	return {"W": colour, "w": colour.darkened(0.35), "L": colour.lightened(0.4), "K": Color("#1d140f")}


func _path_of(home: Dictionary) -> PackedVector2Array:
	var path: PackedVector2Array = home.get("path", PackedVector2Array())
	if path.is_empty():
		path = PackedVector2Array([home["at"]])
	return path


func _duration(kind: String, path: PackedVector2Array) -> float:
	if FLYERS.has(kind):
		return 2.75 + 0.25 * RootArt.noise(KINDS.find(kind), 1)
	if CLIMBERS.has(kind):
		return maxf(0.6, _length(path) / CLIMB_SPEED)
	return FADE_SECONDS


func _length(path: PackedVector2Array) -> float:
	var total := 0.0
	for index in range(path.size() - 1):
		total += path[index].distance_to(path[index + 1])
	return total


func _along(path: PackedVector2Array, distance: float) -> Vector2:
	var left := distance
	for index in range(path.size() - 1):
		var step := path[index].distance_to(path[index + 1])
		if left <= step and step > 0.0:
			return path[index].lerp(path[index + 1], left / step)
		left -= step
	return path[path.size() - 1]


# Position on the swooping curve in from the side. Also sets _heading to the direction of travel.
func _flight(at: Vector2, progress: float) -> Vector2:
	var here := _curve(at, progress)
	_heading = here - _curve(at, maxf(progress - 0.02, 0.0))
	return here


func _curve(at: Vector2, progress: float) -> Vector2:
	# Smoothstep gives a gentle start and a soft settle.
	var u := progress * progress * (3.0 - 2.0 * progress)
	var start := at + FLY_FROM
	var bend := at + FLY_BEND
	return start * (1.0 - u) * (1.0 - u) + bend * 2.0 * (1.0 - u) * u + at * u * u


func _progress(rec: Dictionary) -> float:
	return clampf(_age(rec) / float(rec["duration"]), 0.0, 1.0)


func _age(rec: Dictionary) -> float:
	return _clock - float(rec["born"])


func _time(rec: Dictionary) -> float:
	return _clock + float(rec["phase"])


func _flap(rec: Dictionary, period: float) -> int:
	return int(_age(rec) / period) % 2


# True while fposmod(t, period) lies in [start, start + length).
func _within(t: float, period: float, start: float, length: float) -> bool:
	var phase := fposmod(t, period)
	return phase >= start and phase < start + length
