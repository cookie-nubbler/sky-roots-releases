extends RefCounted

# Pixel sprites for the deeper bugs, the centipede and what root families bring to a fight.
# They face right, except the centipede's parts, which are seen from above and get rotated.

const PixelArt := preload("res://scripts/pixel_art.gd")

const APHID_ROWS: Array[String] = [
	"..c........a.a",
	"...c.lll..a.a.",
	"...lllllll....",
	"..lllmmmmlhh..",
	".lllmmmmmmheh.",
	".llmmmmmmmhhh.",
	".mmmmmmmmmhh..",
	"..dddmmddd....",
	"...f..f..f....",
]
const PILL_BUG_ROWS: Array[String] = [
	"......lldll.......",
	"....lldlldlll.....",
	"...ldlldlldlldl...",
	"..mdmmdmmdmmdmm.a.",
	".mmdmmdmmdmmdmhha.",
	".mmdmmdmmdmmdhheh.",
	".mmdmmdmmdmmdhhhh.",
	"..ddddddddddddhh..",
	"..f..f..f..f..f...",
]
const PILL_BALL_ROWS: Array[String] = [
	"....llll....",
	"..lldlldll..",
	".lldlldlldm.",
	".ldlldlldmm.",
	"lldlldlmdmmd",
	"ldlldlmmdmmd",
	"ldlmdmmdmmdd",
	"mdmmdmmdmmdd",
	".dmmdmmdmdd.",
	".ddmdmmdddd.",
	"..dddmdddd..",
	"....dddd....",
]
const ANTLION_ROWS: Array[String] = [
	"..j..........j..",
	".jj..........jj.",
	".jj...j..j...jj.",
	"..jj..j..j..jj..",
	"...jj.jjjj.jj...",
	"....jjllllmj....",
	"....lleLLemm....",
	"...lllllllmmm...",
	"..lmdmmmmmdmmm..",
	"..mmmdmmmdmmmm..",
	"...ddmmddmmdd...",
	"....dddddddd....",
]
const BOMBARDIER_ROWS: Array[String] = [
	"....SSSSS.........",
	"..SSSssssss....a.a",
	".SSsssssssss..a.a.",
	".Ssssdssssssll....",
	"Sssssskssssslmmhh.",
	"ssssssssssssmmmheh",
	"ksssssssssssmmmhhh",
	".kkkkkkkkkkkmmhhh.",
	"..f..f....f..f....",
	".ff.ff...ff.ff....",
]
const CICADA_ROWS: Array[String] = [
	"....wwwwwww.........",
	"..wwWwwWwwwwlll.....",
	".wwWwwWwwwwlllmmee..",
	"wwwwWwwwwwlmmmmmeee.",
	"wwWwwwwwlmmmmmmmee..",
	".wwwwllmmmmmmmmmm...",
	"...mmdmmdmmdmmmm....",
	"....dddddddddd......",
	".....f..f...f.......",
	"....ff.ff..ff.......",
]
const CENTIPEDE_HEAD_ROWS: Array[String] = [
	"....a.........",
	".....aa....jj.",
	"..llll.a..jj..",
	".lllllllll.j..",
	".llmmmmelll...",
	".mmmmmmmmmm...",
	".llmmmmelll...",
	".lllllllll.j..",
	"..llll.a..jj..",
	".....aa....jj.",
	"....a.........",
]
const CENTIPEDE_SEGMENT_ROWS: Array[String] = [
	"..f....f..",
	"..ff...ff.",
	"...f....f.",
	"..llllll..",
	".lllmmmll.",
	".llmmmmmd.",
	".lmmddmmd.",
	".lmmddmmd.",
	".llmmmmmd.",
	".llmmmmdd.",
	"..dddddd..",
	"...f....f.",
	"..ff...ff.",
	"..f....f..",
]
const CENTIPEDE_TAIL_ROWS: Array[String] = [
	"aa..........",
	".aaa........",
	"...aa.lll...",
	".....llllll.",
	"....lmmmmmd.",
	"....lmmmmmd.",
	"....lmmmmmd.",
	".....dddddd.",
	"...aa.ddd...",
	".aaa........",
	"aa..........",
]
const THORN_BLADE_ROWS: Array[String] = [
	"....r.........",
	"gg.rRrllllll..",
	"ggggRlllllllll",
	"gg.rRrdddddd..",
	"....r.........",
]
const MOON_ROWS: Array[String] = [
	"...lll...",
	".lllllmm.",
	".llcllmm.",
	"lllllmmmd",
	"llllmcmmd",
	"lcllmmmdd",
	".llmmmmd.",
	".mmmmmdd.",
	"...ddd...",
]
const MUSHROOM_ROWS: Array[String] = [
	"...lll...",
	"..lwmmmm.",
	".lmmmwmm.",
	".mwmmmmd.",
	"..ddddd..",
	"...sss...",
	"...sSs...",
	"...sss...",
]
const FLYTRAP_OPEN_ROWS: Array[String] = [
	"t.t.t.....t.t.t",
	".rrr.......rrr.",
	"grRrr.....rrRrg",
	".grRrr...rrRrg.",
	"..grRrr.rrRrg..",
	"...grRrrrRrg...",
	"....ggrrrgg....",
	"......gGg......",
	"..ll..gGg..ll..",
	"...lll.g.lll...",
]
const FLYTRAP_SHUT_ROWS: Array[String] = [
	".....ggggg.....",
	"....gGGGGGg....",
	"...gGGGGGGGg...",
	"..t.t.t.t.t.t..",
	"...t.t.t.t.t...",
	"...gGGGGGGGg...",
	"....gGGGGGg....",
	"......gGg......",
	"..ll..gGg..ll..",
	"...lll.g.lll...",
]
const DANDELION_SEED_ROWS: Array[String] = [
	"..w.w..",
	"w.www.w",
	".wwwww.",
	"..wsw..",
	"...s...",
	"...s...",
	"...b...",
	"...b...",
]

static var aphid := PixelArt.Sprite.new(APHID_ROWS, _aphid_palette)
static var pill_bug := PixelArt.Sprite.new(PILL_BUG_ROWS, _bug_palette)
static var pill_ball := PixelArt.Sprite.new(PILL_BALL_ROWS, _bug_palette)
static var antlion := PixelArt.Sprite.new(ANTLION_ROWS, _antlion_palette)
static var bombardier := PixelArt.Sprite.new(BOMBARDIER_ROWS, _bombardier_palette)
static var cicada := PixelArt.Sprite.new(CICADA_ROWS, _cicada_palette)
static var centipede_head := PixelArt.Sprite.new(CENTIPEDE_HEAD_ROWS, _centipede_palette)
static var centipede_segment := PixelArt.Sprite.new(CENTIPEDE_SEGMENT_ROWS, _centipede_palette)
static var centipede_tail := PixelArt.Sprite.new(CENTIPEDE_TAIL_ROWS, _centipede_palette)
static var thorn_blade := PixelArt.Sprite.new(THORN_BLADE_ROWS, _thorn_blade_palette)
static var moon := PixelArt.Sprite.new(MOON_ROWS, _moon_palette)
static var mushroom := PixelArt.Sprite.new(MUSHROOM_ROWS, _mushroom_palette)
static var flytrap_open := PixelArt.Sprite.new(FLYTRAP_OPEN_ROWS, _flytrap_palette)
static var flytrap_shut := PixelArt.Sprite.new(FLYTRAP_SHUT_ROWS, _flytrap_palette)
static var dandelion_seed := PixelArt.Sprite.new(DANDELION_SEED_ROWS, _dandelion_palette)


static func _bug_palette(body_color: Color) -> Dictionary:
	return {
		"l": body_color.lightened(0.22),
		"m": body_color,
		"d": body_color.darkened(0.35),
		"h": body_color.darkened(0.15),
		"e": Color("#14100c"),
		"a": body_color.lightened(0.35),
		"f": body_color.darkened(0.5),
	}


static func _aphid_palette(body_color: Color) -> Dictionary:
	return {
		"l": body_color.lightened(0.25),
		"m": body_color,
		"d": body_color.darkened(0.25),
		"h": body_color.darkened(0.12),
		"e": Color("#14100c"),
		"a": body_color.darkened(0.3),
		"c": body_color.darkened(0.35),
		"f": body_color.darkened(0.45),
	}


static func _antlion_palette(body_color: Color) -> Dictionary:
	return {
		"j": Color("#4a2a1c"),
		"l": body_color.lightened(0.2),
		"m": body_color,
		"d": body_color.darkened(0.35),
		"e": Color("#14100c"),
		"L": body_color.lightened(0.35),
	}


static func _bombardier_palette(body_color: Color) -> Dictionary:
	return {
		"S": Color("#5f7fa8"),
		"s": Color("#33476b"),
		"k": Color("#1e2a44"),
		"l": body_color.lightened(0.2),
		"m": body_color,
		"h": body_color.darkened(0.12),
		"e": Color("#14100c"),
		"a": body_color.lightened(0.2),
		"d": Color("#1e2a44"),
		"f": body_color.darkened(0.55),
	}


static func _cicada_palette(body_color: Color) -> Dictionary:
	return {
		"w": Color("#cfe6dc"),
		"W": Color("#8fb5a8"),
		"l": body_color.lightened(0.25),
		"m": body_color,
		"d": body_color.darkened(0.35),
		"e": Color("#d8493a"),
		"f": body_color.darkened(0.5),
	}


static func _centipede_palette(body_color: Color) -> Dictionary:
	return {
		"l": body_color.lightened(0.2),
		"m": body_color,
		"d": body_color.darkened(0.35),
		"e": Color("#ffd36b"),
		"a": body_color.lightened(0.4),
		"j": Color("#e5c39c"),
		"f": Color("#e0a03c"),
	}


static func _thorn_blade_palette(body_color: Color) -> Dictionary:
	return {
		"r": Color("#e2445c"),
		"R": Color("#ff8a98"),
		"g": Color("#4e8a3c"),
		"l": Color("#fbe3d6"),
		"d": Color("#d99aa0"),
	}


static func _moon_palette(body_color: Color) -> Dictionary:
	return {
		"l": body_color.lightened(0.35),
		"m": body_color,
		"d": body_color.darkened(0.25),
		"c": body_color.darkened(0.15),
	}


static func _mushroom_palette(body_color: Color) -> Dictionary:
	return {
		"l": body_color.lightened(0.3),
		"m": body_color,
		"d": body_color.darkened(0.4),
		"w": Color("#fff4dc"),
		"s": Color("#e8dcc0"),
		"S": Color("#bfaf8c"),
	}


static func _flytrap_palette(body_color: Color) -> Dictionary:
	return {
		"g": body_color.darkened(0.2),
		"G": body_color,
		"l": body_color.darkened(0.4),
		"r": Color("#d8495a"),
		"R": Color("#f2828a"),
		"t": Color("#f2f0c8"),
	}


static func _dandelion_palette(body_color: Color) -> Dictionary:
	return {
		"w": Color("#fdfaf0"),
		"s": Color("#cfc8b0"),
		"b": body_color.darkened(0.3),
	}
