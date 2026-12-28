extends RefCounted

# Pixel icons for the floor map, the pause menu and the end screens. Each icon is a square
# of characters looked up in COLOURS, where '.' is empty. The two bosses use their own sprites.

const PixelArt := preload("res://scripts/pixel_art.gd")
const BugSprites := preload("res://scripts/bug_sprites.gd")
const Borer := preload("res://scripts/prototype_boss.gd")
const LeafSprites := preload("res://scripts/leaf_sprites.gd")

const COLOURS := {
	"l": Color("#b5d35c"), "g": Color("#7dbb4f"), "G": Color("#4b7538"),
	"w": Color("#fff1bc"), "y": Color("#e6bc62"), "Y": Color("#a8763a"),
	"t": Color("#d9ae74"), "b": Color("#8c6239"), "B": Color("#553a22"),
	"r": Color("#d9584c"), "R": Color("#8f2f2a"),
	"s": Color("#a9b5ae"), "S": Color("#64736d"),
	"c": Color("#81d6ba"), "C": Color("#3f8a78"),
	"p": Color("#c79af0"), "P": Color("#7d5a94"),
	"k": Color("#14231f"), "W": Color("#ffffff"),
}
const CENTIPEDE_COLOR := Color(0.64, 0.29, 0.16)
const BORER_COLOR := Color(0.45, 0.2, 0.18)

const ICONS := {
	"start": [
		"............",
		".lll....lll.",
		"llggl..lggll",
		"lggggllggggl",
		".ggggGGgggg.",
		"..gggGGggg..",
		".....GG.....",
		".....GG.....",
		".....GG.....",
		"...bbbbbb...",
		"..btbbbtbb..",
		".bbbbtbbbbb.",
	],
	"burrow": [
		"............",
		"....tttt....",
		"..ttbbbbtt..",
		".tbbBBBBbbt.",
		".tbBkkkkBbt.",
		"tbBkkkkkkBbt",
		"tbBkkkkkkBbt",
		"tbBkkkkkkBbt",
		"tbBkkkkkkBbt",
		"tbBkkkkkkBbt",
		"bbbbbbbbbbbb",
		"............",
	],
	"treasure": [
		"............",
		"...yyyyyy...",
		"..yYYYYYYy..",
		".yYYYYYYYYy.",
		".yYYYYYYYYy.",
		".yyyywwyyyy.",
		".yYYYwwYYYy.",
		".yYYYkkYYYy.",
		".yYYYwwYYYy.",
		".yYYYYYYYYy.",
		".yyyyyyyyyy.",
		"............",
	],
	"challenge": [
		".rr......rr.",
		"rr........rr",
		"rr........rr",
		"rrr......rrr",
		".rrrrrrrrrr.",
		"..rrrrrrrr..",
		".rrwwrrwwrr.",
		".rrwkrrkwrr.",
		".rrrrrrrrrr.",
		"..rRRRRRRr..",
		"...RwRRwR...",
		"....w..w....",
	],
	"heart": [
		"............",
		"..rrr..rrr..",
		".rwwrrrrrrr.",
		".rwrrrrrrrr.",
		".rrrrrrrrrR.",
		".rrrrrrrrrR.",
		"..rrrrrrrR..",
		"...rrrrrR...",
		"....rrrR....",
		".....rR.....",
		"............",
		"............",
	],
	"clock": [
		"....yyyy....",
		"..yywwwwyy..",
		".ywwwwwwwwy.",
		".ywwwkwwwwy.",
		"ywwwwkwwwwwy",
		"ywwwwkwwwwwy",
		"ywwwwkkkkwwy",
		"ywwwwwwwwwwy",
		".ywwwwwwwwy.",
		".ywwwwwwwwy.",
		"..yywwwwyy..",
		"....yyyy....",
	],
	"bug": [
		"...S....S...",
		"....S..S....",
		"....ssss....",
		"S..sskkss..S",
		".SsssSSsssS.",
		"...ssSSss...",
		"SSsssSSsssSS",
		"...ssSSss...",
		".SsssSSsssS.",
		"S..ssSSss..S",
		"....sSSs....",
		"............",
	],
	"star": [
		".....yy.....",
		".....yy.....",
		"....ywwy....",
		"....ywwy....",
		"yyyywwwwyyyy",
		".yywwwwwwyy.",
		"..yywwwwyy..",
		"..yywwwwyy..",
		".yywwyywwyy.",
		".yyyy..yyyy.",
		"yyy......yyy",
		"............",
	],
	"root": [
		"....bttb....",
		"....bttb....",
		"...bbttbb...",
		"b..bttbb....",
		"bbbbttb..b..",
		".b.bttbbbbb.",
		"...bttb..b..",
		"....tbb.....",
		"..bbtb......",
		".bb.tb.b....",
		".b..tbbb....",
		".....b......",
	],
	"stairs": [
		"............",
		".ccc........",
		".cCc........",
		".cCccc......",
		".cCCCc......",
		".cCCCccc....",
		".cCCCCCc....",
		".cCCCCCccc..",
		".cCCCCCCCc..",
		".cCCCCCCCccc",
		".cCCCCCCCCCc",
		".ccccccccccc",
	],
	"fertilizer": [
		"....l..l....",
		"....lggl....",
		".....GG.....",
		"...tttttt...",
		"....BBBB....",
		"...tttttt...",
		"..twtttttb..",
		".twttllttbb.",
		".tttlggltbb.",
		".ttttGGttbb.",
		"..ttttttbb..",
		"...bbbbbb...",
	],
	"rock": [
		"............",
		"............",
		"....ssss....",
		"...sWsssS...",
		"..sWssssSS..",
		"..ssssSsSS..",
		".sssssSsSSS.",
		".ssSssssSSS.",
		".sssSsssSSS.",
		"..SSSSSSSS..",
		"............",
		"............",
	],
	"tuber": [
		"............",
		"......bb....",
		".....b......",
		"...ttttt....",
		"..twtttttb..",
		".twttttBttb.",
		".tttBtttttb.",
		".ttttttttbb.",
		".ttttttBtbb.",
		"..ttBtttbb..",
		"...bbbbbb...",
		"............",
	],
	"basket": [
		"....tttt....",
		"...t....t...",
		"..t.rr.g.t..",
		"..trrrrggt..",
		"..trrrrggt..",
		"tttttttttttt",
		".bttbttbttb.",
		".tbttbttbtt.",
		".bttbttbttb.",
		".tbttbttbtt.",
		"..bbbbbbbb..",
		"............",
	],
	"tree": [
		"....gggg....",
		"..ggllgggg..",
		".gglllggggg.",
		".gllggggggG.",
		"ggggggggggGG",
		"gggggGggggGG",
		".ggGggggGGG.",
		"..GGGbbGGG..",
		".....tb.....",
		".....tb.....",
		"....ttbb....",
		"...tt..bb...",
	],
	"leaf": [
		"..........l.",
		".......ggll.",
		".....gggllg.",
		"...ggggllgg.",
		"..ggggllggg.",
		"..gggllggGg.",
		".gggllggGgg.",
		".ggllggGgg..",
		".gllgggggg..",
		".llgggGG....",
		".lgG........",
		"GG..........",
	],
	"play": [
		"..ll........",
		"..lgll......",
		"..lgggll....",
		"..lgggggll..",
		"..lggggggGl.",
		"..lgggggggGl",
		"..lgggggggGl",
		"..lggggggGl.",
		"..lgggggGG..",
		"..lgggGG....",
		"..lgGG......",
		"..GG........",
	],
	"gear": [
		".....ss.....",
		".ss.ssss.ss.",
		".ssssssssss.",
		"..sssSSsss..",
		".sssS..Ssss.",
		"sssS....Ssss",
		"sssS....Ssss",
		".sssS..Ssss.",
		"..sssSSsss..",
		".ssssssssss.",
		".ss.ssss.ss.",
		".....ss.....",
	],
	"keycap": [
		".tttttttttt.",
		"twwwwwwwwwwt",
		"twwwwwwwwwwt",
		"twwkkkkkkwwt",
		"twwkwwwwwwwt",
		"twwkkkkkwwwt",
		"twwkwwwwwwwt",
		"twwkkkkkkwwt",
		"twwwwwwwwwwt",
		"tttttttttttt",
		"bbbbbbbbbbbb",
		".bbbbbbbbbb.",
	],
	"retry": [
		"............",
		"....cccc..c.",
		"..cccccccccc",
		".ccC....cccc",
		".cc....ccccc",
		"cc..........",
		"cc........cc",
		".cc......cc.",
		".ccC....ccC.",
		"..cccccccC..",
		"....cccC....",
		"............",
	],
	"key": [
		"...yyyy.....",
		"..yyyyyy....",
		".yyY..Yyy...",
		".yy....yy...",
		".yyY..Yyy...",
		"..yyyyyy....",
		"...yyyy.....",
		"....yy......",
		"....yyyy....",
		"....yy......",
		"....yyyyy...",
		"....yy......",
	],
	"shield": [
		".cccccccccc.",
		".cwwwwCCCCc.",
		".cwwwwCCCCc.",
		".cwwwwCCCCc.",
		".cwwwwCCCCc.",
		".cCCCCwwwwc.",
		".cCCCCwwwwc.",
		"..cCCCwwwc..",
		"..cCCCwwwc..",
		"...cCCwwc...",
		"....cCwc....",
		".....cc.....",
	],
	"skull": [
		"...wwwwww...",
		"..wwwwwwww..",
		".wwwwwwwwww.",
		".wwwwwwwwww.",
		".wkkkwwkkkw.",
		".wkkkwwkkkw.",
		".wkkwwwwkkw.",
		".wwwwkkwwww.",
		"..wwwwwwww..",
		"...wkwkwk...",
		"...wwwwww...",
		"............",
	],
	"crown": [
		"............",
		".y...yy...y.",
		".y...yy...y.",
		".yy.yyyy.yy.",
		".yyyywwyyyy.",
		".yyywwwwyyy.",
		".yywwyywwyy.",
		".yyyyyyyyyy.",
		".YrYYccYYrY.",
		".YYYYYYYYYY.",
		".yyyyyyyyyy.",
		"............",
	],
	"dice": [
		"............",
		".wwwwwwwwww.",
		".wkkwwwwkkw.",
		".wkkwwwwkkw.",
		".wwwwwwwwww.",
		".wwwwkkwwww.",
		".wwwwkkwwww.",
		".wwwwwwwwww.",
		".wkkwwwwkkw.",
		".wkkwwwwkkw.",
		".tttttttttt.",
		"............",
	],
	"speaker": [
		".....t...c..",
		"....tt....c.",
		"...ttt.c..c.",
		"ttttbt..c..c",
		"ttttbt..c..c",
		"ttttbt..c..c",
		"ttttbt..c..c",
		"ttttbt..c..c",
		"ttttbt..c..c",
		"...ttt.c..c.",
		"....tt....c.",
		".....t...c..",
	],
	"screen": [
		"............",
		"tttttttttttt",
		"tCCCCCCCCCCt",
		"tCcccCCCCCCt",
		"tCccCCCCCCCt",
		"tCcCCCCCCCCt",
		"tCCCCCCCCCCt",
		"tCCCCCCCCCCt",
		"tttttttttttt",
		"....bbbb....",
		"...bbbbbb...",
		"............",
	],
	"aim": [
		".....rr.....",
		".....rr.....",
		"...rrrrrr...",
		"..rr....rr..",
		"..r......r..",
		"rrr..rr..rrr",
		"rrr..rr..rrr",
		"..r......r..",
		"..rr....rr..",
		"...rrrrrr...",
		".....rr.....",
		".....rr.....",
	],
	"door": [
		"...bbbbbb...",
		"..bttttttb..",
		".btBBBBBBtb.",
		".btBkkkkBtb.",
		".btBkkkkBtb.",
		".btBkkkkBtb.",
		".btBkkykBtb.",
		".btBkkkkBtb.",
		".btBkkkkBtb.",
		".btBkkkkBtb.",
		".bbbbbbbbbb.",
		"............",
	],
	"sword": [
		".........sss",
		"........sWs.",
		".......sWs..",
		"......sWs...",
		".....sWs....",
		".y..sWs.....",
		".yysWs......",
		"..yys.......",
		"..byyy......",
		".bb..yy.....",
		"bb..........",
		"b...........",
	],
}

static var _sprites := {}


# Draws an icon centred on a point, size units high.
static func draw(canvas: CanvasItem, id: String, center: Vector2, size: float, alpha := 1.0) -> void:
	match id:
		"centipede":
			_draw_sprite(canvas, BugSprites.centipede_head, CENTIPEDE_COLOR, center, size, alpha)
		"borer":
			_draw_sprite(canvas, Borer.borer_body, BORER_COLOR, center, size, alpha)
		_:
			if not ICONS.has(id):
				push_error("There is no icon named %s." % id)
				return
			if not _sprites.has(id):
				var rows: Array[String] = []
				rows.assign(ICONS[id])
				_sprites[id] = PixelArt.Sprite.new(rows, func(_color: Color) -> Dictionary: return COLOURS)
			_draw_sprite(canvas, _sprites[id], Color.WHITE, center, size, alpha)


# Wide sprites are fitted by their width, so every icon stays inside its square.
static func _draw_sprite(
	canvas: CanvasItem, sprite: PixelArt.Sprite, color: Color, center: Vector2, size: float, alpha: float
) -> void:
	var pixel := size / maxf(sprite.size.x, sprite.size.y)
	var corner := center - sprite.size * pixel * 0.5
	sprite.draw_outline(canvas, corner, pixel, minf(pixel, size / 12.0), false, alpha)
	sprite.draw_colours(canvas, color, corner, pixel, false, alpha)


# The leaf that a tree sends down, standing still. tree comes from tree_types.gd.
static func draw_leaf(
	canvas: CanvasItem, tree: Dictionary, center: Vector2, size: float, mirrored := false, alpha := 1.0
) -> void:
	var body := LeafSprites.body(tree["leaf"], false)
	var feet: PixelArt.Sprite = LeafSprites.feet["stand"]
	var pixel := size / (body.size.y + feet.size.y)
	var corner := center - Vector2(body.size.x, body.size.y + feet.size.y) * pixel * 0.5
	var feet_corner := corner + Vector2(0.0, body.size.y * pixel)
	var color: Color = tree["leaf_color"]
	body.draw_outline(canvas, corner, pixel, pixel, mirrored, alpha)
	feet.draw_outline(canvas, feet_corner, pixel, pixel, mirrored, alpha)
	body.draw_colours(canvas, color, corner, pixel, mirrored, alpha)
	feet.draw_colours(canvas, color, feet_corner, pixel, mirrored, alpha)


# An icon as a control, for rows and buttons built from containers.
static func control(id: String, size: float) -> Control:
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(size, size)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A pixel of space on each side leaves room for the outline.
	icon.draw.connect(func() -> void: draw(icon, id, icon.size * 0.5, size - 4.0))
	return icon
