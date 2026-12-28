extends RefCounted

# Pixel heads and bodies for each kind of leaf. They are built once and shared,
# so drawing a leaf costs no mesh work per frame.
const PixelArt := preload("res://scripts/pixel_art.gd")

# The leaf is a small pixel sprite in a three-quarter view, drawn facing right.
# l light, m shade, d stem, v vein, e eye, w glint, b body, f foot, '.' empty
# Every head is 13 rows of 16 cells and keeps its eyes in the same cells (rows 8-10),
# so the face reads the same on every leaf kind.
const OAK_FRONT: Array[String] = [
	"..d.............",
	"..dd............",
	"..mdl...........",
	"..mllmmmm.......",
	"..mlllvmmmm.....",
	"..mllllvmmmmm...",
	".mlllvllvmmmmm..",
	".mlllvlvllllllm.",
	".mllllvlwellwell",
	".mlllvlleelleell",
	".mmllllleelleelm",
	"..mmmlllllllllm.",
	"...mmmmmmmmmm...",
]
const OAK_BACK: Array[String] = [
	"..d.............",
	"..dd............",
	"..mdl...........",
	"..mllmmmm.......",
	"..mlllvmmmm.....",
	"..mllllvmmmmm...",
	".mlllvllvmmmmm..",
	".mlllvllvmmvmmm.",
	".mllllvlvmvmmmmm",
	".mllllllvvmmvmmm",
	".mmlllvlvmvmmmmm",
	"..mmmllvvmmmmmm.",
	"...mmmmmmmmmm...",
]
const PETAL_FRONT: Array[String] = [
	"....mmm...mmm...",
	"...mlllm.mlllm..",
	"..mlllllvlllllm.",
	".mllllllvllllllm",
	".mllllllvllllllm",
	".mlllllllllllllm",
	".mllllllvllllllm",
	".mllllvllllllllm",
	".mllllllwellwelm",
	".mlllllleelleelm",
	".mmllllleelleelm",
	"..mlllllllllllm.",
	"....mmmmmmmmm...",
]
const PETAL_BACK: Array[String] = [
	"....mmm...mmm...",
	"...mlllm.mlllm..",
	"..mlllllvlllllm.",
	".mllllllvllllllm",
	".mllllllvllllllm",
	".mlllllllllllllm",
	".mllllllvllllllm",
	".mllllvllllllllm",
	".mllllllmmllmmlm",
	".mllllllmmllmmlm",
	".mmlllllmmllmmlm",
	"..mlllllllllllm.",
	"....mmmmmmmmm...",
]
const WILLOW_FRONT: Array[String] = [
	"dv..............",
	"lvlm............",
	".lllvlm.........",
	"..llvllm........",
	"...llvllm.......",
	"....llvllm......",
	".....llvlllm....",
	"......lllvllllm.",
	".....lllwellwelm",
	"....lllleelleelm",
	"....mllleelleelm",
	"......lllvllm...",
	".......llvm.....",
]
const WILLOW_BACK: Array[String] = [
	"dv..............",
	"lvlm............",
	".lllvlm.........",
	"..llvllm........",
	"...llvllm.......",
	"....llvllm......",
	".....llvlllm....",
	"......lllvllllm.",
	".....lllmmllmmlm",
	"....llllmmllmmlm",
	"....mlllmmllmmlm",
	"......lllvllm...",
	".......llvm.....",
]
const PINE_FRONT: Array[String] = [
	".......d........",
	"......mvm.......",
	".....mlvlm......",
	".....mvvvm......",
	".....mlvlm......",
	"....mllvllm.....",
	"..mmlllvlllmm...",
	".mlllllvlllllm..",
	".mlllllvwellwe..",
	".mlllllveellee..",
	"mllllllveelleem.",
	"mmmmlllvllllmmm.",
	"....mmmmmmmm....",
]
const PINE_BACK: Array[String] = [
	".......d........",
	"......mvm.......",
	".....mlvlm......",
	".....mvvvm......",
	".....mlvlm......",
	"....mllvllm.....",
	"..mmlvvvvvlmm...",
	".mvvvvlvllvvvm..",
	".mvllllvllllvm..",
	".mlvvvvvvvvvlm..",
	"mllvlllvllllvlm.",
	"mmmmlllvllllmmm.",
	"....mmmmmmmm....",
]
const MAPLE_FRONT: Array[String] = [
	".......d........",
	".......m........",
	"......mvm.......",
	"..mmmmlvlmmmm...",
	"...mlllvlllm....",
	"....mllvllm.....",
	"...mvllvllvm....",
	"..mlvllvllvlm...",
	".mvllvlvwellwem.",
	".mvvvvvveevveem.",
	".mmmvvvveevmeem.",
	"....mllvllm.....",
	"....mmmmmmmm....",
]
const MAPLE_BACK: Array[String] = [
	".......d........",
	".......m........",
	"......mvm.......",
	"..mmmmlvlmmmm...",
	"...mvvvvvvvm....",
	"....mllvllm.....",
	"...mvllvllvm....",
	"..mlvllvllvlm...",
	".mvvvvvvvvvvvmm.",
	".mvvvvvvvvvvvlm.",
	".mmmvvvvvvvmmmm.",
	"....mllvllm.....",
	"....mmmmmmmm....",
]
const BAOBAB_FRONT: Array[String] = [
	"......mmm.......",
	"......mvm.......",
	"..mm..mvm..mm...",
	".mllm.mvm.mllm..",
	"..mm.mlvlm.mm...",
	"mmvvmvvvvvmvvmm.",
	"mlllvvvvvvvlllm.",
	".mlllvvvvvlllm..",
	".mlllllvwellwe..",
	".mlllllleellee..",
	"..mmlllleelmee..",
	"....mlllllm.....",
	"....mmmmmmmm....",
]
const BAOBAB_BACK: Array[String] = [
	"......mmm.......",
	"......mvm.......",
	"..mm..mvm..mm...",
	".mvvm.mvm.mvvm..",
	"..mm.mvvvm.mm...",
	"mmvvmvvvvvmvvmm.",
	"mlllvvvvvvvlllm.",
	".mlllvvvvvlllm..",
	".mlllllvlllllm..",
	".mlllllllllllm..",
	"..mmlllllllmm...",
	"....mlllllm.....",
	"....mmmmmmmm....",
]
const THORN_FRONT: Array[String] = [
	".d...........dd.",
	".dd..mmm..m.dd..",
	"...dmllvmmlmd...",
	"..mllllvlllm.m..",
	".mlllllvllllmm..",
	".mlllllvlllllm..",
	"mllllllvlllllm..",
	".mlllllvllllllm.",
	".mlllllvwellwe..",
	".mmllllveellee..",
	"...mlmlveemmee..",
	"....m.mvlm......",
	"....mmmmmmmm....",
]
const THORN_BACK: Array[String] = [
	".d...........dd.",
	".dd..mmm..m.dd..",
	"...dmllvmmlmd...",
	"..mvvvvvvvvm.m..",
	".mlllllvllllmm..",
	".mlllllvlllllm..",
	"mllllllvlllllm..",
	".mlvvvvvvvvvvlm.",
	".mlllllvlllllm..",
	".mmllllvllllm...",
	"...mlmlvllmmm...",
	"....m.mvlm......",
	"....mmmmmmmm....",
]
# Birch: a pointed tip, a wide lower half, a saw-toothed edge, a central vein and side veins.
const BIRCH_FRONT: Array[String] = [
	".......d........",
	".......mm.......",
	"......mllm......",
	"....m.mmlm.m....",
	"....mllmlllm....",
	"...mllmmmllmm...",
	"..mmddlmlllllm..",
	"...mlllmlmmlmm..",
	".mmmllmmwellwem.",
	"..mlldlmeelleem.",
	".mmllllmeelleemm",
	"...mddlmlllldm..",
	"....mmmmmmmmm...",
]
const BIRCH_BACK: Array[String] = [
	".......d........",
	".......mm.......",
	"......mllm......",
	"....m.mmlm.m....",
	"....mllmlllm....",
	"...mllmmmllmm...",
	"..mmddlmllldlm..",
	"...mlllmlmmlmm..",
	".mmmllmmmllllmm.",
	"..mlldlmllmmlm..",
	".mmllllmlllddlmm",
	"...mddlmlllllm..",
	"....mmmmmmmmm...",
]
# Palm: a round face in the lower half with five separate fronds above it: one straight up,
# two leaning out and two drooping at the ends.
const PALM_FRONT: Array[String] = [
	".....mm....mm...",
	"...mmllm..mllmm.",
	"..mllmllmmllmllm",
	".mlm.mmllllmm.ml",
	".mm.mmllvvllmm.m",
	".m.mllmlvvlmllm.",
	"...mlm.mllm.mlm.",
	"...mm.mlllllm.m.",
	".....mllwellwem.",
	".....mlleelleem.",
	".....mlleelleem.",
	".....mllllllmm..",
	"......mmmmmm....",
]
const PALM_BACK: Array[String] = [
	".....mm....mm...",
	"...mmllm..mllmm.",
	"..mllmllmmllmllm",
	".mlm.mmllllmm.ml",
	".mm.mmllvvllmm.m",
	".m.mllmlvvlmllm.",
	"...mlm.mvvm.mlm.",
	"...mm.mlvvllm.m.",
	".....mllvvllllm.",
	".....mlllvllllm.",
	".....mlllvlllmm.",
	".....mmllllmmm..",
	"......mmmmmm....",
]
# Ginkgo: a wide fan, widest near the top, with a wavy top edge, a notch in the middle and veins fanning from the base.
const GINKGO_FRONT: Array[String] = [
	"..mmmm...mmmm...",
	".mllllm.mllllmm.",
	"mlvlllmmlllvlllm",
	"mllvlllmlllvlllm",
	"mlllvllvllvllllm",
	".mllvllvllvlllm.",
	".mlllvlvlvllllm.",
	"..mllvlvlvlllm..",
	"..mlllvlwellwem.",
	"...mllvleelleem.",
	"...mlllveelleem.",
	"....mllvvlllm...",
	".....mmmmmmm....",
]
const GINKGO_BACK: Array[String] = [
	"..mmmm...mmmm...",
	".mllllm.mllllmm.",
	"mlvlllmmlllvlllm",
	"mllvlllmlllvlllm",
	"mlllvllvllvllllm",
	".mllvllvllvlllm.",
	".mlllvlvlvllllm.",
	"..mllvlvlvlllm..",
	"..mlllvvvlllllm.",
	"...mllvvvllllm..",
	"...mlllvvllllm..",
	"....mllvvlllm...",
	".....mmmmmmm....",
]
const BODY: Array[String] = [
	".....bbbbbb.....",
	"....lbbbbbb.....",
	".....bbbbbb.....",
]
const FEET_STAND: Array[String] = [
	"......ff..ff....",
]
const FEET_LEFT: Array[String] = [
	".....ff....ff...",
]
const FEET_RIGHT: Array[String] = [
	".......ffff.....",
]


static func palette(color: Color) -> Dictionary:
	return {
		"l": color, "m": color.darkened(0.18),
		"d": color.darkened(0.45), "v": color.lightened(0.45), "e": Color("#14231f"),
		"w": Color.WHITE, "b": color.darkened(0.42), "f": Color("#8a6247"),
	}


# Joins a head with the shared body rows. Typed arrays lose their type under +,
# so this builds a fresh Array[String] instead.
static func _join(head: Array[String], rest: Array[String]) -> Array[String]:
	var rows: Array[String] = []
	rows.append_array(head)
	rows.append_array(rest)
	return rows


static var fronts := {
	"oak": PixelArt.Sprite.new(_join(OAK_FRONT, BODY), palette),
	"petal": PixelArt.Sprite.new(_join(PETAL_FRONT, BODY), palette),
	"willow": PixelArt.Sprite.new(_join(WILLOW_FRONT, BODY), palette),
	"pine": PixelArt.Sprite.new(_join(PINE_FRONT, BODY), palette),
	"maple": PixelArt.Sprite.new(_join(MAPLE_FRONT, BODY), palette),
	"baobab": PixelArt.Sprite.new(_join(BAOBAB_FRONT, BODY), palette),
	"thorn": PixelArt.Sprite.new(_join(THORN_FRONT, BODY), palette),
	"birch": PixelArt.Sprite.new(_join(BIRCH_FRONT, BODY), palette),
	"palm": PixelArt.Sprite.new(_join(PALM_FRONT, BODY), palette),
	"ginkgo": PixelArt.Sprite.new(_join(GINKGO_FRONT, BODY), palette),
}
static var backs := {
	"oak": PixelArt.Sprite.new(_join(OAK_BACK, BODY), palette),
	"petal": PixelArt.Sprite.new(_join(PETAL_BACK, BODY), palette),
	"willow": PixelArt.Sprite.new(_join(WILLOW_BACK, BODY), palette),
	"pine": PixelArt.Sprite.new(_join(PINE_BACK, BODY), palette),
	"maple": PixelArt.Sprite.new(_join(MAPLE_BACK, BODY), palette),
	"baobab": PixelArt.Sprite.new(_join(BAOBAB_BACK, BODY), palette),
	"thorn": PixelArt.Sprite.new(_join(THORN_BACK, BODY), palette),
	"birch": PixelArt.Sprite.new(_join(BIRCH_BACK, BODY), palette),
	"palm": PixelArt.Sprite.new(_join(PALM_BACK, BODY), palette),
	"ginkgo": PixelArt.Sprite.new(_join(GINKGO_BACK, BODY), palette),
}
static var feet := {
	"stand": PixelArt.Sprite.new(FEET_STAND, palette),
	"left": PixelArt.Sprite.new(FEET_LEFT, palette),
	"right": PixelArt.Sprite.new(FEET_RIGHT, palette),
}


# Returns the head-and-body sprite for a leaf kind. Unknown ids fall back to oak.
static func body(leaf_id: String, facing_away: bool) -> PixelArt.Sprite:
	var table: Dictionary = backs if facing_away else fronts
	var key := leaf_id if table.has(leaf_id) else "oak"
	return table[key] as PixelArt.Sprite
